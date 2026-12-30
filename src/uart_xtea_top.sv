
module uart_xtea_top #(
    parameter int unsigned CLKS_PER_BIT = 434
) (
    input  logic clk,
    input  logic rst_n,
    input  logic uart_rx,
    output logic uart_tx
);

    logic       rx_valid;
    logic [7:0] rx_data;

    logic       stream_valid;
    logic [7:0] stream_data;
    logic       stream_ready;

    logic       tx_ready;

    uart_rx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) u_uart_rx (
        .clk       (clk),
        .rst_n     (rst_n),
        .rx        (uart_rx),
        .out_valid (rx_valid),
        .out_data  (rx_data)
    );

    xtea_stream u_xtea_stream (
        .clk       (clk),
        .rst_n     (rst_n),
        .in_valid  (rx_valid),
        .in_data   (rx_data),
        .out_valid (stream_valid),
        .out_data  (stream_data),
        .out_ready (tx_ready)
    );

    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) u_uart_tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .in_valid (stream_valid),
        .in_data  (stream_data),
        .in_ready (tx_ready),
        .tx       (uart_tx)
    );

endmodule
