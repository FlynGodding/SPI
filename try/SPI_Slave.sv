module SPI_Slave (
    input  logic sclk,
    input  logic mosi,
    input  logic cs_n,
    output logic miso
);
    // Our fake 6-byte SHTP Packet: [LenLSB, LenMSB, Channel, Seq, Gyro1, Gyro2]
    logic [7:0] packet_rom [0:5] = '{8'h06, 8'h00, 8'h03, 8'h00, 8'hBB, 8'hAA};
    logic [7:0] shift_out;
    logic [2:0] byte_idx; 
    logic [2:0] bit_cnt;  // Track Bits

    assign miso = (!cs_n) ? shift_out[7] : 1'bZ;

    always_ff @(negedge sclk or posedge cs_n) begin
        if (cs_n) begin
            byte_idx  <= 0;
            bit_cnt   <= 0;
            shift_out <= packet_rom[0];
        end else begin
            // Accurately count 8 bits before loading the next byte
            if (bit_cnt == 7) begin
                bit_cnt <= 0;
                if (byte_idx < 5) begin
                    byte_idx  <= byte_idx + 1;
                    shift_out <= packet_rom[byte_idx + 1];
                end else begin
                    shift_out <= 8'h00; // Pad with zeros if master keeps clocking
                end
            end else begin
                bit_cnt   <= bit_cnt + 1;
                shift_out <= {shift_out[6:0], 1'b0};
            end
        end
    end
endmodule