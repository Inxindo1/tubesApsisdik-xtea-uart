
module uart_tx #(
    parameter int unsigned CLKS_PER_BIT = 434
) (
    input  logic clk,
    input  logic rst_n,
    input  logic in_valid,
    input  logic [7:0] in_data,
    output logic in_ready,
    output logic tx
);

    typedef enum logic [1:0] {
        TX_IDLE,
        TX_START,
        TX_DATA,
        TX_STOP
    } state_t;

    state_t state;

    int unsigned clk_count;
    logic [2:0] bit_index;
    logic [7:0] data_buffer;

    always_comb begin
        in_ready = (state == TX_IDLE);
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= TX_IDLE;
            clk_count   <= 0;
            bit_index   <= 0;
            data_buffer <= 8'd0;
            tx          <= 1'b1;
        end else begin
            case (state)

                TX_IDLE: begin
                    tx        <= 1'b1;
                    clk_count <= 0;
                    bit_index <= 0;

                    if (in_valid && in_ready) begin
                        data_buffer <= in_data;
                        state       <= TX_START;
                    end
                end

                TX_START: begin
                    tx <= 1'b0;

                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 0;
                        state     <= TX_DATA;
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                TX_DATA: begin
                    tx <= data_buffer[bit_index];

                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 0;

                        if (bit_index == 3'd7) begin
                            bit_index <= 0;
                            state     <= TX_STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                TX_STOP: begin
                    tx <= 1'b1;

                    if (clk_count == CLKS_PER_BIT - 1) begin
                        clk_count <= 0;
                        state     <= TX_IDLE;
                    end else begin
                        clk_count <= clk_count + 1;
                    end
                end

                default: begin
                    state     <= TX_IDLE;
                    clk_count <= 0;
                    tx        <= 1'b1;
                end

            endcase
        end
    end

endmodule
