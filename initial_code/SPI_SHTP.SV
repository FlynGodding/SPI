module spi_protocol (

input logic rst_n,
input logic clk,
input logic spi_tick,
input logic miso,
input logic h_intn,
output logic wake_n,
output logic mosi,
output logic cs_n,
output logic sclk

);

typedef enum logic [3:0] {
      reset,
      wake_assert,
      config_start,
      config_clk_low,
      config_clk_high,
      config_done,
      ack_wait,
      ack_start,
      ack_clk_low,
      ack_done,
      read_idle,
      read_start,
      read_clk_low,
      read_clk_high,
      ack_clk_high,
      read_done
} state_t;

localparam cfg_len = 21;
localparam total_len = 19;

state_t current_state, next_state;
logic [2:0] bit_count;
logic [4:0] byte_count;
logic [7:0] rx_byte;
logic config_bit;
logic [7:0] config_data [0:20];

assign config_bit = config_data[byte_count][7 - bit_count];

always_ff @(posedge clk or negedge rst_n) begin
if (rst_n == 0) begin
bit_count <= 0;
byte_count <= 0;
rx_byte <= 0;
end
else if (current_state == ack_done || current_state == config_done || current_state == read_done) begin
bit_count <= 0;
byte_count <= 0;
end
else if (spi_tick == 1 && (current_state == config_clk_high || current_state == ack_clk_high || current_state == read_clk_high)) begin
bit_count <= bit_count + 1;
if (current_state == read_clk_high) begin
rx_byte <={rx_byte[6:0], miso};
end
 if (bit_count == 7) begin
byte_count <= byte_count + 1;
bit_count <= 0;
end
end
end

always_ff @(posedge clk or negedge rst_n) begin
if (rst_n == 0)
      current_state <= reset;
else begin
      if (spi_tick == 1)
            current_state <= next_state;
      end
end

always_comb begin
      next_state = current_state;
      cs_n = 1'b1;
      sclk = 1'b1;
      mosi = 1'b0;
      wake_n = 1'b1;

case (current_state)
reset: begin
      next_state = wake_assert;
end

wake_assert: begin
      wake_n = 1'b0;
      if (h_intn == 0) begin
      next_state = config_start;
      end
end
config_start: begin
      wake_n = 1'b0;
      cs_n = 1'b0;
      next_state = config_clk_low;
end
config_clk_low: begin
      cs_n = 1'b0;
      sclk = 1'b0;
      wake_n = 1'b0;
      mosi = config_bit;
      next_state = config_clk_high;
end
config_clk_high: begin
      cs_n = 1'b0;
      wake_n =1'b0;
      mosi = config_bit;
      if (bit_count < 7)
      next_state = config_clk_low;
      else if (bit_count == 7 && byte_count < cfg_len)
      next_state = config_clk_low;
      else if (bit_count == 7 && byte_count == cfg_len - 1)
      next_state = config_done;
end
config_done: begin
      next_state = ack_wait;
end
ack_wait: begin
if (h_intn == 0)
 next_state = ack_start;
end
ack_start: begin
cs_n = 1'b0;
next_state = ack_clk_low;
end
ack_clk_low: begin
cs_n = 1'b0;
sclk = 1'b0;
next_state = ack_clk_high;
end
ack_clk_high: begin
cs_n = 1'b0;
sclk = 1'b1;
if (bit_count < 7)
next_state = ack_clk_low;
else if (bit_count == 7 && byte_count == 2)
next_state = ack_clk_low;
else if (bit_count == 7 && byte_count < total_len)
next_state = ack_clk_low;
else if (bit_count == 7 && byte_count == total_len - 1)
next_state = ack_done;
end
ack_done: begin
      next_state = read_idle;
end
read_idle: begin
      if (h_intn == 0) begin
      next_state = read_start;
      end   
end
read_start: begin
      cs_n = 1'b0;
      next_state = read_clk_low;
end
read_clk_low: begin
      cs_n = 1'b0;
      sclk = 1'b0;
      next_state = read_clk_high;
end
read_clk_high: begin
      cs_n = 1'b0;
      if (bit_count < 7)
      next_state = read_clk_low;
      else if (bit_count == 7 && byte_count == 2)
      next_state = read_clk_low;
      else if (bit_count == 7 && byte_count < total_len)
      next_state = read_clk_low;
      else if (bit_count == 7 && byte_count == total_len - 1)
      next_state = read_done;
end
read_done: begin
      next_state = read_idle;
end
endcase
end
endmodule