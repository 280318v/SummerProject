/*
connect_four2 と field_update2.vで書いてる
*/

module CONNECT_FOUR2 (
    // クロック、リセット
    input CLK, SW9,

    // ボタン
    input [12:0] nBIN, //SW(0~2), KEY(3~13)

    // 7セグ
    output [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    
    // VGA
    output [3:0] VGA_R, VGA_G, VGA_B,
    // output       VGA_HS, VGA_VS
    output       VGA_HS, VGA_VS,

    // LED
    output wire [7:0] LEDR
);
//コントローラー接続確認
assign LED[0] = ~nBIN[9];   // P1 決定
assign LED[1] = ~nBIN[10];  // P1 右
assign LED[2] = ~nBIN[11];  // P1 下
assign LED[3] = ~nBIN[12];  // P1 左
assign LED[4] = ~nBIN[5];   // P2 決定
assign LED[5] = ~nBIN[6];   // P2 右
assign LED[6] = ~nBIN[7];   // P2 下
assign LED[7] = ~nBIN[8];   // P2 左

//スイッチ入力,チャタリング回路の接続
//wire [12:0] BOUT;
wire   sw0, sw1, sw2;
wire   key0, key1; 
wire   p1_dec, p1_right, p1_down, p1_left;
wire   p2_dec, p2_right, p2_down, p2_left;

wire [2:0] SW;
wire [1:0] KEY;
reg [3:0] BIN;
assign SW  = {sw2, sw1, sw0};
assign KEY = {key1, key0};
wire turn;
wire[1:0] winner, winner_flag;
always @* begin
    BIN = turn ? 4'b1000 : 4'b0000;

    if      (p1_dec)   BIN = 4'b0001;
    else if (p1_left)  BIN = 4'b0010;
    else if (p1_down)  BIN = 4'b0011;
    else if (p1_right) BIN = 4'b0100;

    else if (p2_dec)   BIN = 4'b1001;
    else if (p2_left)  BIN = 4'b1010;
    else if (p2_down)  BIN = 4'b1011;
    else if (p2_right) BIN = 4'b1100;
end

//不足文のwire
wire [1:0] dir_x;
wire drop;
wire startstop;

wire [7:0] i;
wire [2:0] cur_col;
wire [8:0] fall_y;

wire mv_show;
wire game_end;
wire draw_flag;
wire judge_req;
wire winner_done;

wire result_mode;
wire new_game;
wire game_run;
BTN_IN btn_in( .CLK(CLK), .RST(SW9), .nBIN(nBIN), 
    .BOUT({p1_left, p1_down, p1_right, p1_dec,
    p2_left, p2_down, p2_right, p2_dec, 
    key1, key0,
    sw2, sw1, sw0})
);

// 1Hz生成器の接続
wire EN1HZ;
//wire startstop;

//CNT1SEC cnt1sec( .CLK(CLK), .RST(SW9), .startstop(startstop),  .EN1HZ(EN1HZ));

//0.02秒生成器の接続
//wire tick_20ms;

//CNT20MS cnt20ms( .CLK(CLK), .RST(SW9), .startstop(startstop), .tick_20ms(tick_20ms));

/*begin 甫木元*/
//0.01秒生成器の接続
GEN10HZ GEN10HZ( .CLK(CLK), .RST(SW9), .startstop(startstop),  
    //output
    .EN1HZ(EN1HZ));

wire tick_10ms;

assign winner_flag = game_end ? winner : 2'b00;
CNT10MS cnt10ms( .CLK(CLK), .RST(SW9), .tick_10ms(tick_10ms));

wire [3:0] QH60, QL60;
wire [3:0] QH99, QL99;
wire CD;
wire last_tick;
wire timer_zero;
wire turn_flag;
wire reload;
//00.00の検出
assign timer_zero = (QH60 == 4'd0)
                 && (QL60 == 4'd0)
                 && (QH99 == 4'd0)
                 && (QL99 == 4'd0);
reg prev_turn;
//ターン交代の検出
always @(posedge CLK) begin
    if (SW9)
        prev_turn <= 1'b0;
    else
        prev_turn <= turn;
end

assign reload = (|SW) || (turn != prev_turn);
CNT99 cnt99( .CLK(CLK), .RST(SW9), .EN(EN1HZ && startstop), //画面遷移前にカウントダウンを始めたのでstartstop追加
            .timer_zero(timer_zero), .reload(reload),
    //output
    .last_tick(last_tick), .QH(QH99), .QL(QL99), .CD(CD));

CNT60 cnt60( .CLK(CLK), .RST(SW9), .EN(CD), .SW({sw2, sw1, sw0}), .reload(reload), .last_tick(last_tick), 
    //output
    .QH(QH60), .QL(QL60), .turn_flag(turn_flag));
/*end 甫木元*/

//コイン制御の接続
wire [1:0] coin1_move_x, coin1_move_y;
wire [1:0] coin2_move_x, coin2_move_y;


dir_dec dir_dec( .CLK(CLK), .RST(SW9), .turn(turn),
        .p1_left(p1_left), .p1_right(p1_right), .p1_drop(p1_down),
        .p2_left(p2_left), .p2_right(p2_right), .p2_drop(p2_down),
        .out_x(dir_x), .out_drop(drop)        
);

// dir_dec player2(  .CLK(CLK), .RST(SW9), .turn(turn),
//         .p2_left(p2_left), .p2_right(p2_right), .p2_drop(p2_down),
//         .out_x(dir_x), .out_drop(drop)
// );

wire select_valid;
assign select_valid = (SW == 3'b001)
                   || (SW == 3'b010)
                   || (SW == 3'b100);
// 選択した制限時間を保持
reg [2:0] selected_sw;
always @(posedge CLK) begin
    if (SW9)
        selected_sw <= 3'b000;
    else if (select_valid)
        selected_sw <= SW;
end
wire [2:0] display_mode;

CTL_UNIT ctl_unit( .CLK(CLK), .RST(SW9), .KEY({key1, key0}), .SW(selected_sw),
    .BIN(BIN), .winner_flag(winner_flag),.display_mode(display_mode)
    // .left1_btn(p1_left), .down1_btn(p1_down), .right1_btn(p1_right), .dec1_btn(p1_dec),
    // .left2_btn(p2_left), .down2_btn(p2_down), .right2_btn(p2_right), .dec2_btn(p2_dec),
    //.gameover_flag(gameover_flag), .gameclear_flag(gameclear_flag), 
    //.gameover2_flag(gameover2_flag), .gameclear2_flag(gameclear2_flag),
    //.current_mode(current_mode),
    // .startstop(startstop)
);

//CTL_COIN ctl_coin( .CLK(CKL), .RST(SW9), ctl, coin_state);

//フィールド更新の接続
wire [155:0] field1;
wire [155:0] field2;

//begin甫木元
assign result_mode = (display_mode == 3'b010)
                  || (display_mode == 3'b011)
                  || (display_mode == 3'b100);

// KEY1による再対戦
assign new_game = result_mode && (KEY == 2'b10);
assign game_run = display_mode != 000 && !new_game;
field_update2 field_update2( .CLK(CLK), .RST(SW9), .game_run(game_run),
        .dir_x(dir_x), .drop(drop), .tick_10ms(tick_10ms),
        .winner(winner), .winner_done(winner_done), .turn_flag(turn_flag),
        .field1(field1), .field2(field2), .i(i), .turn(turn),
        .cur_col(cur_col), .fall_y(fall_y), .mv_show(mv_show),
        .game_end(game_end), .draw_flag(draw_flag), .judge_req(judge_req),
        .startstop(startstop)
);

WINNER_TURN_CTL winner_turn_ctl( .CLK(CLK), .RST(SW9),
    .i(i),
    .field1(field1),
    .field2(field2),
    .judge_req(judge_req),
//output
    .winner(winner),
    .winner_done(winner_done)
);

// 7セグの接続
// 小数部分（CNT99）
SEG7DEC d0(.DIN(QL99), .nHEX(HEX0));
SEG7DEC d1(.DIN(QH99), .nHEX(HEX1));

// 整数部分（CNT60）
SEG7DEC d2(.DIN(QL60), .nHEX(HEX2));
SEG7DEC d3(.DIN(QH60), .nHEX(HEX3));
assign HEX4 = 8'hff;
assign HEX5 = 8'hff;
//end甫木元

// syncgenの接続
wire PCK;
wire [9:0] HCNT, VCNT;
SYNCGEN syncgen ( 
    .CLK(CLK),
    .RST(SW9),
    .PCK(PCK),
    .VGA_HS (VGA_HS),
    .VGA_VS (VGA_VS),
    .HCNT(HCNT),
    .VCNT(VCNT)
);

// vgaifの接続
VGAIF v0 (
    .PCK(PCK),
    .RST(SW9),
    .HCNT(HCNT),
    .VCNT(VCNT),
    .display_mode(display_mode),
    .field1(field1),
    .field2(field2),
    .turn(turn),
    .cur_col(cur_col),
    .fall_y(fall_y),
    .mv_show(mv_show),
    //output
    .VGA_R(VGA_R),
    .VGA_G(VGA_G),
    .VGA_B(VGA_B)
);
endmodule