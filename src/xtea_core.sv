// XTEA encrypt core: blok 64-bit, kunci 128-bit, 32 round.
// Satu round penuh (update v0 lalu v1) per clock -> 32 siklus di state ROUND.
// Urutan byte big-endian: block_in[63:32]=v0, block_in[31:0]=v1,
//   key[127:96]=k[0], key[95:64]=k[1], key[63:32]=k[2], key[31:0]=k[3].
// block_in dan key harus stabil dari start sampai done.
module xtea_core (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         start,
  input  logic [127:0] key,
  input  logic [63:0]  block_in,
  output logic [63:0]  block_out,
  output logic         busy,
  output logic         done
);
  localparam logic [31:0] DELTA = 32'h9E3779B9;

  typedef enum logic [1:0] {IDLE, LOAD, ROUND, DONE} state_t;
  state_t state, next_state;

  logic [31:0] v0, v1, sum;
  logic [4:0]  round_cnt;

  logic [31:0] k_a, k_b;
  logic [31:0] k0, k1, k2, k3;
  assign k0 = key[127:96];
  assign k1 = key[95:64];
  assign k2 = key[63:32];
  assign k3 = key[31:0];

  logic [31:0] sum_next, v0_next, v1_next;
  logic [1:0]  sel_a, sel_b;
  assign sum_next = sum + DELTA;
  assign sel_a    = sum[1:0];
  assign sel_b    = sum_next[12:11];

  // pilih word kunci: k[sum & 3] dan k[(sum_next >> 11) & 3]
  always_comb begin
    case (sel_a)
      2'd0:    k_a = k0;
      2'd1:    k_a = k1;
      2'd2:    k_a = k2;
      default: k_a = k3;
    endcase
    case (sel_b)
      2'd0:    k_b = k0;
      2'd1:    k_b = k1;
      2'd2:    k_b = k2;
      default: k_b = k3;
    endcase
    v0_next = v0 + ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (sum + k_a));
    v1_next = v1 + ((((v0_next << 4) ^ (v0_next >> 5)) + v0_next) ^ (sum_next + k_b));
  end

  // FSM: transisi
  always_comb begin
    next_state = state;
    case (state)
      IDLE:    if (start)               next_state = LOAD;
      LOAD:                             next_state = ROUND;
      ROUND:   if (round_cnt == 5'd31)  next_state = DONE;
      DONE:                             next_state = IDLE;
      default:                          next_state = IDLE;
    endcase
  end

  // FSM: register dan datapath
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state     <= IDLE;
      v0        <= 32'd0;
      v1        <= 32'd0;
      sum       <= 32'd0;
      round_cnt <= 5'd0;
    end else begin
      state <= next_state;
      case (state)
        LOAD: begin
          v0        <= block_in[63:32];
          v1        <= block_in[31:0];
          sum       <= 32'd0;
          round_cnt <= 5'd0;
        end
        ROUND: begin
          v0        <= v0_next;
          v1        <= v1_next;
          sum       <= sum_next;
          round_cnt <= round_cnt + 5'd1;
        end
        default: ;
      endcase
    end
  end

  assign block_out = {v0, v1};
  assign busy      = (state == LOAD) || (state == ROUND);
  assign done      = (state == DONE);
endmodule
