module CNT99(CLK, RST, CLR, EN, QH, QL, CD, KEY, timer_zero, reload, last_tick);
    input CLK, RST;
    input CLR, EN, KEY;
    // input turn_flag;
    input timer_zero;  // 整数部分と小数部分がすべて0
    input reload;      // 制限時間の再設定　//reloadはトップから入力
    output last_tick;  // 小数部分が01から00になる通知
    output reg[3:0] QH;
    output reg[3:0] QL;
    //output reg turn_flag;
    output CD;

    /*1 DIGIT*/
    always@(posedge CLK) begin
        if(RST | CLR | reload)
            QL <= 4'd0; 
        else if( EN && !timer_zero)  begin
            if(QL == 4'd0)
                QL <= 4'd9;
            else
                QL <= QL - 1'b1;
        end
    end

    /*10 DIGIT*/
    always@(posedge CLK) begin
        if(RST | CLR | reload)
            QH <= 4'd0;
        else if( EN && !timer_zero && QL == 4'd0 )  begin
            if(QH ==4'd0)
                QH <= 4'd9;
            else
                QH <= QH - 1'b1;
        end
    end

    // /*To 1second*/
    // assign CD = (QH == 4'd0 && QL == 4'd0 && EN == 1'b1);

    // 整数部分を1減らす信号
    assign CD = !RST && !CLR && !reload
            && !timer_zero && EN
            && (QH == 4'd0)
            && (QL == 4'd0);

    // 小数部分が01から00になる通知
    assign last_tick = !RST && !CLR && !reload
                    && !timer_zero && EN
                    && (QH == 4'd0)
                    && (QL == 4'd1);

        //FOR TEST
    //assign turn_flag = ~KEY;
    // always @* begin
    //     if(KEY) begin
    //         turn_flag <= 1;
    //     end
    //     else begin
    //         turn_flag <= 0;
    //     end
    // end
endmodule