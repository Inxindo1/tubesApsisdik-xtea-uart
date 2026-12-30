
module uart_rx #(
    parameter int unsigned CLKS_PER_BIT = 434
) (
    input  logic clk,
    input  logic rst_n,
    input  logic rx,
    output logic out_valid,
    output logic [7:0] out_data
);

    localparam int unsigned HALF_BIT = CLKS_PER_BIT / 2;

    typedef enum logic [1:0] {
        RX_IDLE,
        RX_START,
        RX_DATA,
        RX_STOP
    } state_t;

    state_t state;

    logic rx_sync1;
    logic rx_sync2;

    int unsigned clk_count;
    logic [2:0] bit_index;
    logic [7:0] data_buffer;

    // Sinkronisasi input RX dengan dua flip-flop
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end else begin
            rx_sync1 <= rx;
            rx_sync2 <= rx_sync1;
        end
    end

    // FSM UART Receiver
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= RX_IDLE;
            clk_count   <= 0;
            bit_index   <= 0;
            data_buffer <= 8'd0;
            out_data    <= 8'd0;
            out_valid   <= 1'b0;
        end else begin
            out_valid <= 1'b0;

            case (state)

                RX_IDLE: begin
                    clk_count <= 0;
                    bit_index <= 0;

                    if (rx_sync2 == 1'b0) begin
                        state <= RX_START;
                    end
                end

                RX_START: begin
                    if (clk_count == HALF_BIT - 1) begin
                        clk_count <= 0;

                        if (rx_sync2 == 1'b0) begin
                            state <= RX_DATA;
                        end else begin
                            state <= RX_IDLE;
                        end
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                RX_DATA: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 0;
                        data_buffer[bit_index] <= rx_sync2;

                        if (bit_index == 3'd7) begin
                            state <= RX_STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                RX_STOP: begin
                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 0;
                        state <= RX_IDLE;

                        if (rx_sync2 == 1'b1) begin
                            out_data  <= data_buffer;
                            out_valid <= 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                default: begin
                    state <= RX_IDLE;
                    clk_count <= 0;
                end

            endcase
        end
    end

endmodule
