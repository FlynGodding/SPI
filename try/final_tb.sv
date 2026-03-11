module final_tb();

    logic clk;
    logic rst_n;

    logic hintn;
    logic waken;

    logic sclk;
    logic mosi;
    logic miso;
    logic cs_n;

    logic [31:0] header_data;
    logic [15:0] gyro_data; 

    // Instantiate Top
    SPI_Top u_top (
        .clk(clk), .rst_n(rst_n),
        .hintn(hintn), .waken(waken),
        .sclk(sclk), .mosi(mosi), .miso(miso), .cs_n(cs_n),
        .header_data(header_data),
        .gyro_data(gyro_data) 
    );

    // Instantiate Mock Slave
    SPI_Slave u_slave (
        .sclk(sclk), .mosi(mosi), .cs_n(cs_n), .miso(miso)
    );

    // 25MHz Clock
    always #20 clk = ~clk;

    initial begin
        // Initialize
        clk   = 0;
        rst_n = 0;
        hintn = 1; 

        #100 rst_n = 1;
        #100;

        $display("Sensor dropping HINTN low...");
        hintn = 0;

        // Wait dynamically for transaction to finish
        wait(cs_n == 0); 
        wait(cs_n == 1); 

        $display("Sensor pulling HINTN high...");
        hintn = 1;

        #200;
        $display("Final Header Data received: %h", header_data);
        $display("Final Gyro Data received:   %h", gyro_data);
        $stop;
    end

endmodule