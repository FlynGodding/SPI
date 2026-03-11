module SPI_Top (
    input  logic       clk,
    input  logic       rst_n,

    input  logic       hintn,   
    output logic       waken,   
    output logic       rstn,    

    output logic       sclk,
    output logic       mosi,
    input  logic       miso,
    output logic       cs_n,

    output logic [31:0] header_data, 
    output logic [15:0] gyro_data   
);

    logic [7:0] master_data_in;
    logic       master_start;
    logic [7:0] master_data_out;
    logic       master_busy;
    
    // dummy wire to catch the Master's old, glitchy CS_N output
    logic       dummy_cs; 

    SPI_Master u_master (
        .clk(clk), .rst_n(rst_n),
        .data_in(master_data_in), .start(master_start),
        .data_out(master_data_out), .busy(master_busy),
        .sclk(sclk), .mosi(mosi), .miso(miso), 
        .cs_n(dummy_cs) // Disconnect master from the real cs_n pin
    );

    typedef enum logic [2:0] {INIT, IDLE, TRIGGER_BYTE, WAIT_BYTE, DONE} top_state_t;
    top_state_t state;

    logic [15:0] byte_count;    
    logic [15:0] packet_length; 

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= INIT;
            waken          <= 1;
            rstn           <= 0;
            cs_n           <= 1; // Default CS_N to High
            master_start   <= 0;
            master_data_in <= 8'h00;
            byte_count     <= 0;
            header_data    <= 0;
            gyro_data      <= 0;
            packet_length  <= 4; 
        end else begin
            case (state)
                INIT: begin
                    rstn  <= 1;
                    waken <= 1;
                    cs_n  <= 1;
                    state <= IDLE;
                end

                IDLE: begin
                    cs_n <= 1; // Keep high while idle
                    if (hintn == 0) begin
                        byte_count    <= 0;
                        packet_length <= 4; 
                        cs_n          <= 0; // Wake up the sensor and HOLD IT!
                        state         <= TRIGGER_BYTE;
                    end
                end

                TRIGGER_BYTE: begin
                    cs_n         <= 0; 
                    master_start <= 1;
                    state        <= WAIT_BYTE;
                end

                WAIT_BYTE: begin
                    cs_n         <= 0; 
                    master_start <= 0;
                    
                    if (master_busy == 0 && master_start == 0) begin
                        
                        if (byte_count < 4) begin
                            // Shift in from the left for Little Endian
                            header_data <= {master_data_out, header_data[31:8]};
                            
                            // Safely update the full 16-bit packet_length register
                            if (byte_count == 0) packet_length <= {packet_length[15:8], master_data_out};
                            if (byte_count == 1) packet_length <= {1'b0, master_data_out[6:0], packet_length[7:0]};
                        end else begin
                            // Shift in from the left for Little Endian
                            gyro_data <= {master_data_out, gyro_data[15:8]};
                        end
                        
                        // Defensive check: use >= instead of == to prevent infinite loops
                        if (byte_count >= (packet_length - 1)) begin
                            state <= DONE;
                        end else begin
                            byte_count <= byte_count + 1;
                            state      <= TRIGGER_BYTE; 
                        end
                    end
                end
                DONE: begin
                    cs_n <= 1; // Transaction is fully complete, release the bus!
                    if (hintn == 1) begin
                        state <= IDLE;
                    end
                end
            endcase
        end
    end
endmodule