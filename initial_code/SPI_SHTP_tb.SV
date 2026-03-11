   `timescale 1ns / 1ps

module tb_spi_protocol();

    // --- 1. Signals connecting to UUT (Unit Under Test) ---
    logic rst_n;
    logic clk;
    logic spi_tick;
    logic miso;
    logic h_intn;
    
    logic wake_n;
    logic mosi;
    logic cs_n;
    logic sclk;

    // --- 2. Instantiate Your Module ---
    spi_protocol uut (
        .rst_n(rst_n),
        .clk(clk),
        .spi_tick(spi_tick),
        .miso(miso),
        .h_intn(h_intn),
        .wake_n(wake_n),
        .mosi(mosi),
        .cs_n(cs_n),
        .sclk(sclk)
    );

    // --- 3. Clock Generation (25 MHz) ---
    // 1 / 25MHz = 40ns period (20ns HIGH, 20ns LOW)
    initial begin
        clk = 0;
        forever #20 clk = ~clk; 
    end

    // --- 4. SPI Tick Generation (e.g., 2.5 MHz SPI Clock) ---
    // Divides the 25MHz clock by 10 to generate a 1-cycle tick
    logic [3:0] tick_counter = 0;
    always_ff @(posedge clk) begin
        if (tick_counter == 9) begin
            tick_counter <= 0;
            spi_tick <= 1'b1;
        end else begin
            tick_counter <= tick_counter + 1;
            spi_tick <= 1'b0;
        end
    end

    // --- 5. Sensor Emulation (MISO logic) ---
    // The BNO085 shifts data out on the falling edge of the SPI clock.
    // We toggle MISO here so your rx_byte receives dummy data (like 10101010)
    always_ff @(negedge sclk) begin
        if (!cs_n) begin
            miso <= ~miso; 
        end else begin
            miso <= 1'b0; // Default state when CS is high
        end
    end

    // --- 6. Main Simulation Stimulus ---
    initial begin
        // Initialize Inputs
        rst_n  = 0;
        h_intn = 1; // Sensor interrupt is active LOW, so idle is HIGH

        $display("==================================================");
        $display("[%0t] Starting SPI Protocol Simulation at 25 MHz", $time);
        $display("==================================================");

        // Hold reset for 200ns (5 clock cycles)
        #200;
        rst_n = 1;
        $display("[%0t] Reset released. Waiting for wake_n to drop...", $time);

        // --- PHASE 1: Wake & Config ---
        // Wait for your module to pull wake_n low
        wait (wake_n == 0);
        #400; // Small physical delay
        $display("[%0t] wake_n asserted by UUT. Sensor responding with h_intn = 0", $time);
        
        // Sensor responds by pulling h_intn low
        h_intn = 0;

        // Wait for the config phase to finish (UUT enters config_done state)
        wait (uut.current_state == uut.config_done);
        $display("[%0t] Config phase complete. Sensor releasing h_intn.", $time);
        #200;
        h_intn = 1;

        // --- PHASE 2: ACK Phase ---
        #1000; // Sensor does some internal processing...
        $display("[%0t] Sensor pulling h_intn low for ACK phase...", $time);
        h_intn = 0;

        // Wait for UUT to finish reading the ACK (ack_done state)
        wait (uut.current_state == uut.ack_done);
        $display("[%0t] ACK phase complete. Sensor releasing h_intn.", $time);
        #200;
        h_intn = 1;

        // --- PHASE 3: Read Phase ---
        #1000; // Sensor gathers new data...
        $display("[%0t] Sensor pulling h_intn low for READ phase...", $time);
        h_intn = 0;

        // Wait for UUT to finish reading data (read_done state)
        wait (uut.current_state == uut.read_done);
        $display("[%0t] READ phase complete. Sensor releasing h_intn.", $time);
        #200;
        h_intn = 1;

        // Finish up
        #1000;
        $display("==================================================");
        $display("[%0t] Simulation Finished Successfully!", $time);
        $display("==================================================");
        $finish;
    end

endmodule