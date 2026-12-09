// Pembungkus byte-stream untuk xtea_core: kunci konstan, data per byte.
// Menerima 8 byte (MSB dulu) lewat in_valid/in_data, mengenkripsi, lalu
// mengeluarkan 8 byte ciphertext lewat out_valid/out_data (ditahan sampai out_ready).
// Pin hanya 21 (bukan 190+), jadi cocok untuk dijalankan di LibreLane.
// Modul ini juga controller untuk xtea_top: uart_rx -> xtea_stream -> uart_tx.
module xtea_stream #(
  parameter logic [127:0] KEY = 128'h000102030405060708090a0b0c0d0e0f
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       in_valid,
  input  logic [7:0] in_data,
  output logic       out_valid,
  output logic [7:0] out_data,
  input  logic       out_ready
);
  typedef enum logic [1:0] {RX_BLOCK, START, ENCRYPT, TX_BLOCK} state_t;
  state_t state, next_state;

  logic [63:0] shift_reg;
  logic [2:0]  byte_cnt;
  logic        core_start, core_busy, core_done;
  logic [63:0] core_out;

  xtea_core u_core (
    .clk       (clk),
    .rst_n     (rst_n),
    .start     (core_start),
    .key       (KEY),
    .block_in  (shift_reg),
    .block_out (core_out),
    .busy      (core_busy),
    .done      (core_done)
  );

  always_comb begin
    next_state = state;
    case (state)
      RX_BLOCK: if (in_valid && byte_cnt == 3'd7)  next_state = START;
      START:                                       next_state = ENCRYPT;
      ENCRYPT:  if (core_done)                     next_state = TX_BLOCK;
      TX_BLOCK: if (out_ready && byte_cnt == 3'd7) next_state = RX_BLOCK;
      default:                                     next_state = RX_BLOCK;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state     <= RX_BLOCK;
      shift_reg <= 64'd0;
      byte_cnt  <= 3'd0;
    end else begin
      state <= next_state;
      case (state)
        RX_BLOCK: if (in_valid) begin
          shift_reg <= {shift_reg[55:0], in_data};
          byte_cnt  <= byte_cnt + 3'd1;
        end
        ENCRYPT: if (core_done) begin
          shift_reg <= core_out;
          byte_cnt  <= 3'd0;
        end
        TX_BLOCK: if (out_ready) begin
          shift_reg <= {shift_reg[55:0], 8'd0};
          byte_cnt  <= byte_cnt + 3'd1;
        end
        default: ;
      endcase
    end
  end

  assign core_start = (state == START);
  assign out_valid  = (state == TX_BLOCK);
  assign out_data   = shift_reg[63:56];

  // core_busy tidak dipakai di sini; dibiarkan terhubung agar port lengkap
  logic unused_busy;
  assign unused_busy = core_busy;
endmodule
