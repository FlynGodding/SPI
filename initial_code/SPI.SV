//SPI communication with four peripheral devices
module SPI (rst,clk,data_send_m,data_send_s,start_comm,CS_in);

//parameters
parameter PAUSE=5;                 //Number of clock cycles between transmit and receive
parameter LENGTH_SEND_M=8;         //Length of sent data (Master->Slave unit)
parameter LENGTH_SEND_S=8;         //Length of sent data (Slave unit-->Controller)
parameter LENGTH_RECIEVED_M=8;     //Length of recieved data (Slave unit-->Controller)
parameter LENGTH_RECIEVED_S=8;     //Length of recieved data (Master-->Slave unit)
parameter LENGTH_COUNT_M=5;        //Default: LENGTH_SEND_C+LENGTH_SEND_P+PAUSE+2=28 -->5 bit counter
parameter LENGTH_COUNT_S=5;        //Default: LENGTH_SEND_C+LENGTH_SEND_P+2=18 -->5 bit counter
parameter SLAVE_COUNT=1;       //Number of Slaves
parameter SLAVE_SELECT=0;      //Slave unit select signals (log2 of SLAVE_COUNT)

//Input signals
input logic rst;                              //Active high logic
input logic clk;                              //Controller's clock
input logic [LENGTH_SEND_M-1:0] data_send_m;  //Data to be sent from the master
input logic [LENGTH_SEND_S-1:0] data_send_s;  //Data to be sent from the slave unit
input logic start_comm;                       //Rises to logic high upon communication initiation
input logic [SLAVE_SELECT-1:0] CS_in;     //Chip-select (set in the TB)

//Internal signals
logic MOSI;                                   //Master-Out Slave-In
wire MISO;                                    //Master-in Slave-out //changed from logic to support multiple drivers
logic SCK;                                    //Shared serial clock
logic CS;                                     //Chip select
logic [LENGTH_SEND_S-1:0] MISO_register;      //Holds the data received at the Master unit
logic [LENGTH_SEND_M-1:0] MOSI_register;    //Holds the data recieved at the Slave unit (SPI_P_0)
logic [SLAVE_COUNT-1:0] CS_out;           //One-hot encoding

//Controller instantiation
SPI_Master #(.PAUSE(PAUSE), .LENGTH_SEND(LENGTH_SEND_M), .LENGTH_RECIEVED(LENGTH_RECIEVED_M), .LENGTH_COUNT(LENGTH_COUNT_M), .SLAVE_COUNT(SLAVE_COUNT), .PERIPHERY_SELECT(SLAVE_SELECT)) SPI_M_0(.rst(rst),
                                .clk(clk),
                                .SCK(SCK),
                                .COPI(MOSI),
                                .CIPO(MISO),
                                .data_send(data_send_m),
                                .start_comm(start_comm),
                                .CS_in(CS_in),
                                .CS_out(CS_out),
                                .CIPO_register(MISO_register)
);

SPI_Slave #(.LENGTH_SEND(LENGTH_SEND_P), .LENGTH_RECIEVED(LENGTH_RECIEVED_P), .LENGTH_COUNT(LENGTH_COUNT_P), .PAUSE(PAUSE)) SPI_S_0(.SCK(SCK),
                                .COPI(COPI),
                                .CIPO(CIPO),
                                .CS(CS_out[0]),
                                .data_send(data_send_s),
                                .rst(rst),
                                .COPI_register(MOSI_register)
);

endmodule