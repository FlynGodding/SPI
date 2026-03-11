module SPI_Assign(

    input  logic        CLOCK_50,  // 50 MHz system clock
    input  logic [3:0]  KEY,       // Pushbuttons (active-low)
    output logic [9:0]  LEDR,      // 10 Red LEDs
    output logic [7:0]  LEDG,      // 8 Green LEDs
    inout  logic [35:0] GPIO_0     // The  GPIO_0 header
);

    // Internal wires to connect modules together
    logic clk25mhz_wire;
    logic [31:0] header_data;
    logic [15:0] gyro_data;

    // 1. Instantiate the Clock Divider
    gen25mhz inst1 (
        .clk50mhz (CLOCK_50),
        .clk25mhz (clk25mhz_wire)
    );
    

    SPI_Top u_spi (
        .clk         (clk25mhz_wire),
        .rst_n       (~KEY[0]),         // Connect Reset to Button 0
        
       
        .sclk        (GPIO_0[0]),      // PIN_A13 (SCL)
        .mosi        (GPIO_0[1]),      // PIN_B13 (DI)
        .miso        (GPIO_0[2]),      // PIN_A14 (SDA)
        .cs_n        (GPIO_0[3]),      // PIN_B14 (CS)
        .hintn       (GPIO_0[4]),      // PIN_A15 (INT)
        .waken       (GPIO_0[5]),      // PIN_B15 (WAKE)
        .rstn        (GPIO_0[6]),      // PIN_A16 (RST)
        
        // Connect the data to our internal wires
        .header_data (header_data),
        .gyro_data   (gyro_data)
    );

    // 3. Route the Gyro Data to the Physical LEDs
    assign LEDR[9:0] = gyro_data[9:0];   // Lower 10 bits to Red LEDs
    assign LEDG[5:0] = gyro_data[15:10]; // Upper 6 bits to Green LEDs
    assign LEDG[7:6] = 2'b00;            // Keep the last 2 Green LEDs off

endmodule