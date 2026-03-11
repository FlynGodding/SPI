module SPI_SHTP (
    input logic clk,               // System clock
    input logic rst,               // Active low reset
    
    // --- User Interface (From your main FPGA logic) ---
    input logic        send_shtp,  // Trigger to send a packet
    input logic [15:0] shtp_len,   // Packet Length (Header Bytes 0 & 1)
    input logic [7:0]  shtp_chan,  // Channel (Header Byte 2)
    input logic [7:0]  shtp_seq,   // Sequence Number (Header Byte 3)
    input logic [7:0]  payload,    // The actual data to send after header
    output logic       shtp_done,  // Tells your main logic we finished sending
    
    // --- Physical FPGA Pins (To BNO085) ---
    output logic MOSI,             // Master-Out Slave-In
    input  wire  MISO,             // Master-In Slave-Out
    output logic SCK,              // Serial Clock
    output logic CS                // Chip Select
);

    // Internal signals to talk to the SPI_Master
    logic [7:0] master_data_in;
    logic       master_start;
    logic       master_busy; 
    logic [7:0] master_data_out;

    // --- SHTP State Machine ---
    typedef enum logic [3:0] {
        IDLE,
        SEND_LEN_LSB, WAIT_LEN_LSB,
        SEND_LEN_MSB, WAIT_LEN_MSB,
        SEND_CHAN,    WAIT_CHAN,
        SEND_SEQ,     WAIT_SEQ,
        SEND_PAYLOAD, WAIT_PAYLOAD,
        DONE
    } state_t;
    
    state_t state, next_state;

    // State Register
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) state <= IDLE;
        else      state <= next_state;
    end

    // Next State & Output Logic
    always_comb begin
        // Default values
        next_state   = state;
        master_start = 1'b0;
        master_data_in = 8'h00;
        shtp_done    = 1'b0;

        case (state)
            IDLE: begin
                if (send_shtp) next_state = SEND_LEN_LSB;
            end

            // Byte 0: Length LSB
            SEND_LEN_LSB: begin
                master_data_in = shtp_len[7:0]; // Bottom 8 bits
                master_start   = 1'b1;
                next_state     = WAIT_LEN_LSB;
            end
            WAIT_LEN_LSB: begin
                if (!master_busy && !master_start) next_state = SEND_LEN_MSB;
            end

            // Byte 1: Length MSB
            SEND_LEN_MSB: begin
                master_data_in = shtp_len[15:8]; // Top 8 bits
                master_start   = 1'b1;
                next_state     = WAIT_LEN_MSB;
            end
            WAIT_LEN_MSB: begin
                if (!master_busy && !master_start) next_state = SEND_CHAN;
            end

            // Byte 2: Channel
            SEND_CHAN: begin
                master_data_in = shtp_chan;
                master_start   = 1'b1;
                next_state     = WAIT_CHAN;
            end
            WAIT_CHAN: begin
                if (!master_busy && !master_start) next_state = SEND_SEQ;
            end

            // Byte 3: Sequence
            SEND_SEQ: begin
                master_data_in = shtp_seq;
                master_start   = 1'b1;
                next_state     = WAIT_SEQ;
            end
            WAIT_SEQ: begin
                if (!master_busy && !master_start) next_state = SEND_PAYLOAD;
            end

            // Byte 4: Payload (Example for 1 byte of payload)
            SEND_PAYLOAD: begin
                master_data_in = payload;
                master_start   = 1'b1;
                next_state     = WAIT_PAYLOAD;
            end
            WAIT_PAYLOAD: begin
                if (!master_busy && !master_start) next_state = DONE;
            end

            DONE: begin
                shtp_done = 1'b1;
                if (!send_shtp) next_state = IDLE; // Wait for trigger to clear
            end
            
            default: next_state = IDLE;
        endcase
    end

    // --- SPI Master Instantiation ---
    // This is the "Truck Driver" taking our bytes and pushing them over the wires
    SPI_Master #(
        .LENGTH_SEND(8), 
        .LENGTH_RECIEVED(8)
        // Add your Clock Divider parameters here!
    ) SPI_M_0 (
        .clk(clk),
        .rst(rst),
        .data_send(master_data_in),    // Driven by FSM
        .start_comm(master_start),     // Driven by FSM
        .busy(master_busy),            // Read by FSM (Ensure your Master outputs a busy/done signal!)
        .CIPO_register(master_data_out),
        .SCK(SCK),                     // Physical Pin
        .COPI(MOSI),                   // Physical Pin
        .CIPO(MISO),                   // Physical Pin
        .CS(CS)                        // Physical Pin
    );

endmodule