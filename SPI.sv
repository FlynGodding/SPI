module SPI_Top (
    input  logic       clk,
    input  logic       rst_n,

    input  logic       hintn,   
    output logic       waken,   
    output logic       rstn,    

    output logic       sclk,
    output logic       mosi,
    input  logic       miso,
    output logic       cs_n, // Top module will now control this directly!

    output logic [31:0] header_data, 
    output logic [15:0] gyro_data   
);

    logic [7:0] master_data_in;
    logic       master_start;
    logic [7:0] master_data_out;
    logic       master_busy;
    
    // NEW: A dummy wire to catch the Master's old, glitchy CS_N output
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

module SPI_Master (

    input logic         clk,        // 25 MHz system clock
    input logic         rst_n,      // Active-low reset
    input logic [7:0]   data_in,    // Data-Byte to send
    input logic         start,      // Set High to start the transer
    output logic [7:0]  data_out,   // Data-Byte received
    output logic        busy,       // High when SPI is active

    // SPI interface to the sensor
    output logic        sclk,       // SPI clock (for now 2.5 MHz)
    output logic        mosi,       // Master Out Slave In
    input logic         miso,       // Master In Slave Out
    output logic        cs_n       // Active-low chip Select        
);


    // The following section will devide the chips clk cycle to match the SPI clk cycle
    // We need 10 chip clk cycles per SPI cycle 
    logic [3:0] clk_cnt;    
    logic       spi_tick; 

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin
            clk_cnt  <= 0;
            spi_tick <= 0;
        end else if (busy) begin
            if (clk_cnt == 4) begin
                clk_cnt  <= 0;
                spi_tick <= 1; // Pulses every half SPI-clock period
            end else begin
                clk_cnt  <= clk_cnt + 1;
                spi_tick <= 0;
            end
        end else begin
            clk_cnt  <= 0;
            spi_tick <= 0;
        end
    end


    // --- 2. State Machine & Shift Logic ---
    typedef enum logic [1:0] {IDLE, TRANSFER, DONE} state_t;
    state_t state, next_state;

    logic [2:0] bit_cnt;      // Counts from 0 to 7 (8 bits)
    logic [7:0] shift_reg;    // Holds the data being sent/received

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            sclk      <= 0; // Assuming SPI Mode 0 (CPOL=0)
            cs_n      <= 1; // Chip select is active low
            mosi      <= 0;
            bit_cnt   <= 0;
            shift_reg <= 0;
            busy      <= 0;
        end else begin
            case (state)
                IDLE: begin
                    if (start) begin
                        shift_reg <= data_in; // Load data
                        mosi      <= data_in[7]; // NEW: Pre-load the first bit!
                        cs_n      <= 0;       // Pull CS low to wake sensor
                        busy      <= 1;
                        bit_cnt   <= 0;
                        sclk      <= 0;
                        state     <= TRANSFER;
                    end
                end

                TRANSFER: begin
                    if (spi_tick) begin
                        sclk <= ~sclk;
                        if (sclk == 0) begin 
                            // RISING EDGE: Sample MISO
                            shift_reg <= {shift_reg[6:0], miso};
                        end else begin
                            // FALLING EDGE: Shift MOSI
                            mosi <= shift_reg[7];
                            
                            // Only move to DONE after the cycle is truly finished
                            if (bit_cnt == 7) begin
                                state <= DONE;
                            end else begin
                                bit_cnt <= bit_cnt + 1;
                            end
                        end
                    end
                end
                
                DONE: begin
                    cs_n     <= 1;          // Deselect sensor
                    busy     <= 0;
                    data_out <= shift_reg;  // Output the received byte
                    state    <= IDLE;
                end
            endcase
        end
    end

endmodule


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
    logic [2:0] bit_cnt;  // NEW: Track bits properly!

    assign miso = (!cs_n) ? shift_out[7] : 1'bZ;

    always_ff @(negedge sclk or posedge cs_n) begin
        if (cs_n) begin
            byte_idx  <= 0;
            bit_cnt   <= 0;
            shift_out <= packet_rom[0];
        end else begin
            // NEW: Accurately count 8 bits before loading the next byte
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