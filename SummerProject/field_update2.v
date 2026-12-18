module field_update2(
    input             CLK, RST,
    input             game_run,     // 1: ゲーム中 / 0: 盤面クリア (タイトル画面ができるまでは 1'b1 に固定でOK)
 
    input      [1:0]  dir_x,        // dir_dec から: 01=右, 11=左, 00=なし
    input             drop,         // dir_dec から: 落とす
    input             tick_10ms,    // 10msごとに1クロックだけ1になる信号 (落下速度用)
    input      [1:0]  winner,       // winner_ctl から: 00=なし / 01=P1の勝ち / 10=P2の勝ち
    input             winner_done,  // winner_ctl から: 1=結果が出た (盤面が変わったら、新しい結果が出るまで 0 にしておく)
    input turn_flag,    //制限時間切れを知らせるフラグ

    output reg [155:0] field1,       // プレイヤー1のコイン
    output reg [155:0] field2,       // プレイヤー2のコイン
    output reg [7:0] i,             //落下位置の配列添え字　winner_turn_ctlに送る
    output reg        turn,         // 手番  0=プレイヤー1 / 1=プレイヤー2
    output reg [2:0]  cur_col,      // 上の段で待っているコインの列 (0〜6)
    output reg [8:0]  fall_y,       // 落下量[px]。0 = 上の段、増えるほど下へ
    output            mv_show,      // 1: 横移動中/落下中のコインを描く
    output            game_end,     // 1: 勝負がついた
    output reg         draw_flag,     // 1: 引き分け (盤面が全部埋まった)    
    output judge_req ,
    output startstop
);
 
localparam S_MOVE  = 2'd0,
           S_FALL  = 2'd1,
           S_JUDGE = 2'd2,
           S_END   = 2'd3;
 
localparam [8:0] CELL = 9'd39;      // マスの縦の間隔[px] = 線2 + 中身37 (落下距離の計算用)
 
localparam FALL_SPEED = 4;          // 10msごとに落ちるピクセル数 (大きいほど速い)

localparam[155:0] VALID_MASK =  //勝敗判定で使用
    (156'd127 << 42)
    | (156'd127 << 55)
    | (156'd127 << 68)
    | (156'd127 << 81)
    | (156'd127 << 94)
    | (156'd127 << 107);
 
reg [1:0] state;                    //4つの状態
reg [8:0] target_y;                 // 着地するまでの落下量[px]
reg [2:0] land_row;                 // 着地する行
 
assign mv_show  = (state == S_MOVE) || (state == S_FALL); 
assign game_end = (state == S_END);
assign judge_req = (state == S_JUDGE);  //追加分：winner_turn_ctlで使う
assign startstop = game_run && (state == S_MOVE); //追加分：1Hz生成で使う
 
// どちらかのコインがあるマス
wire [155:0] occupied = field1 | field2;
 
// その列の一番下の空きマスを探す (7 = 列が満杯)
function [2:0] lowest_row;
    input [155:0] occ;
    input [2:0]  col; //盤面、左から0列目
    integer r;     //盤面、上から0行目
    begin
        lowest_row = 3'd7;
        for (r = 0; r < 6; r = r + 1)
            //if (!occ[r*7 + col]) lowest_row = r;    // 下の行ほど後で上書きされる
            if (!occ[107 - r*13 + col]) lowest_row = r; //マスにコインが存在しないか
    end
endfunction

//空いている列を探す(7=前列満杯)
function [2:0] find_col;
    input [155:0] occ;
    integer c;
    begin
        find_col = 3'd7;
        for(c = 6; c >= 0; c = c-1) begin
            if(lowest_row(occ, c[2:0]) != 3'd7)
                find_col = c[2:0];
        end
    end
endfunction
 
wire [2:0] drop_row = lowest_row(occupied, cur_col);
wire       col_full = (drop_row == 3'd7);
 
// 着地用のビット位置
// wire [5:0]  land_idx  = land_row * 6'd7 + cur_col;
// wire [41:0] land_mask = 42'd1 << land_idx;
wire [7:0]   land_idx  = 8'd107 - land_row * 8'd13 + cur_col;
wire [155:0] land_mask = 156'd1 << land_idx;
 
// 次の10msでの落下量 (桁あふれ防止で10bit)
wire [9:0] fall_next = {1'b0, fall_y} + FALL_SPEED;

// 時間切れ時に使用する列
wire [2:0] auto_col = find_col(occupied);
// 強制落下時の着地行
wire [2:0] auto_row =     (auto_col != 3'd7) ? lowest_row(occupied, auto_col) : 3'd7;
 
always @(posedge CLK) begin
    if (RST || !game_run) begin
        field1    <= 156'd0;
        field2    <= 156'd0;
        i         <= 8'd0;     
        turn      <= 1'b0;
        cur_col   <= 3'd3;          // 真ん中の列からスタート
        fall_y    <= 9'd0;
        target_y  <= 9'd0;
        land_row  <= 3'd0;
        draw_flag <= 1'b0;
        state     <= S_MOVE;
    end
    else begin
        case (state)
 
        // ---------- 横移動して待つ ----------
        S_MOVE: begin
            // 時間切れによる強制落下
        if (turn_flag) begin

            // 現在の列に空きがある場合
            if (!col_full) begin
                land_row <= drop_row;
                target_y <= ({6'd0, drop_row} + 9'd1) * CELL;
                fall_y   <= 9'd0;
                state    <= S_FALL;
            end

            // 現在の列が満杯の場合
            else if (auto_col != 3'd7) begin
                cur_col  <= auto_col;
                land_row <= auto_row;
                target_y <= ({6'd0, auto_row} + 9'd1) * CELL;
                fall_y   <= 9'd0;
                state    <= S_FALL;
            end

            // すべての列が満杯の場合
            else begin
                draw_flag <= 1'b1;
                state     <= S_END;
            end
        end

        // 通常の落下操作
        else if (drop) begin                //追加
                if (!col_full) begin                    // 満杯の列には落とせない
                    land_row <= drop_row;
                    target_y <= ({6'd0, drop_row} + 9'd1) * CELL;
                    fall_y   <= 9'd0;
                    state    <= S_FALL;
                end
            end
            else if (dir_x == 2'b01) begin              // 右へ
                if (cur_col < 3'd6) cur_col <= cur_col + 3'd1;
            end
            else if (dir_x == 2'b11) begin              // 左へ
                if (cur_col > 3'd0) cur_col <= cur_col - 3'd1;
            end
        end
 
        // ---------- 落下 (10msごとに動く) ----------
        S_FALL: begin
            if (tick_10ms) begin
                if (fall_next >= {1'b0, target_y}) begin
                    // 着地: 着地行を越えないようにぴったり止めて、盤面に記録
                    fall_y <= target_y;
                    if (!turn) field1 <= field1 | land_mask;
                    else       field2 <= field2 | land_mask;
                    i <= land_idx;  //着地位置を保存
                    state     <= S_JUDGE;
                end
                else begin
                    fall_y <= fall_next[8:0];
                end
            end
        end
 
        // ---------- 勝敗判定 ----------
        S_JUDGE: begin
            if (winner_done) begin                      // winner_ctl の結果が出るまで待つ
                if (winner != 2'b00) begin
                    state <= S_END;                     // 勝者あり
                end
                else if ((occupied & VALID_MASK) == VALID_MASK) begin
                    draw_flag <= 1'b1;
                    state     <= S_END;                 //引き分け
                end
                else begin
                    turn   <= ~turn;                    // 手番交代
                    fall_y <= 9'd0;
                    state  <= S_MOVE;
                end
            end
        end
 
        // ---------- 終了 (game_run が 0 になるか RST まで停止) ----------
        S_END: begin
        end
 
        endcase
    end
end
 
endmodule