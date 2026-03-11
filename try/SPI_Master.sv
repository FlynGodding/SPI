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
