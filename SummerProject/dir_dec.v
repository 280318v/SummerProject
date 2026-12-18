module dir_dec( //方向の決定モジュール
    input            CLK, RST,
    input            turn, // 0=P1 / 1=P2

    /* BTN_IN の出力 BOUT*/
    input            p1_left, p1_right, p1_drop,
    input            p2_left, p2_right, p2_drop,

    output reg [1:0] out_x, // 01=右(+1) / 11=左(-1) / 00=なし
    output reg       out_drop
);

//手番のプレイヤーのボタンだけを選ぶ
wire left_btn  = turn ? p2_left  : p1_left;
wire right_btn = turn ? p2_right : p1_right;
//wire drop_btn  = turn ? p2_drop  : p1_drop;
wire drop1_btn  = turn ? p2_drop  : p1_drop; //前のやつだと片方の入力しか受け付けなかった
wire drop2_btn  = turn ? p1_drop : p2_drop; //left, rightは2bitとってるからいける？

//出力方向を定義  ({left, right} の組み合わせ)
localparam STOP  = 2'b00; //左右同時押しは何もしない
localparam LEFT  = 2'b10;
localparam RIGHT = 2'b01;

reg [1:0] state;

//ボタン入力から方向を決定する
always @(*) begin
    case({left_btn, right_btn})
        2'b10:   state = LEFT;
        2'b01:   state = RIGHT;
        default: state = STOP;      //何も押していない / 左右同時押し
    endcase
end

//出力 (1マス移動の合図)
always @(posedge CLK) begin
    if(RST) begin
        out_x    <= 2'b00;
        out_drop <= 1'b0;
    end
    else begin
        case(state)
            LEFT:    out_x <= 2'b11; // x - 1
            RIGHT:   out_x <= 2'b01; // x + 1
            default: out_x <= 2'b00; // ボタン何も押してないとき
        endcase
        if(drop1_btn || drop2_btn)
            out_drop <= 1'b1;
        else
            out_drop <= 1'b0;  
        //out_drop <= drop_btn;
    end
end

endmodule