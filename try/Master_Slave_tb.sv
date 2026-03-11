module SPI_tb();

    // System signals
    logic       clk;
    logic       rst_n;
    
    // Master control signals
    logic [7:0] data_in;
    logic       start;
    logic [7:0] data_out;
    logic       busy;

    // SPI Bus signals
    logic       sclk;
    logic       mosi;
    logic       miso;
    logic       cs_n;

    // Instantiate Master
    SPI_Master u_master (
        .clk(clk), .rst_n(rst_n), .data_in(data_in), .start(start),
        .data_out(data_out), .busy(busy),
        .sclk(sclk), .mosi(mosi), .miso(miso), .cs_n(cs_n)
    );

    logic [7:0] slave_tx_data = 8'hA5; // Example data: 10100101

    // Instantiate Mock Slave
    SPI_Slave u_slave (
    .sclk(sclk),
    .mosi(mosi),
    .miso(miso),
    .cs_n(cs_n),
    .data_in(slave_tx_data) // CONNECT THIS
);
    // Generate 25MHz Clock (40ns period -> toggles every 20ns)
    always #20 clk = ~clk;

    initial begin
        // Initialize
        clk     = 0;
        rst_n   = 0;
        start   = 0;
        data_in = 8'h00;

        // Release reset
        #100 rst_n = 1;

        // Give it a moment, then start a transfer
        #50;
        data_in = slave_tx_data; // Arbitrary test byte (10100101)
        start   = 1;
        #40;             // Hold start high for 1 clock cycle
        start   = 0;

        // Wait for the transfer to finish
        wait(busy == 0);
        
        // Wait a little longer to observe the end state, then stop
        #200;
        wait(!busy);
        #100;
        if (data_out === slave_tx_data) begin
            $display("SUCCESS: Received %h from Slave correctly!", data_out);
        end else begin
            $display("ERROR: Expected %h, but got %h", slave_tx_data, data_out);
        end
    end

endmodule