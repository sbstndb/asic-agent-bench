# Repair the final AXI-Stream byte
Fix `packet_source.v`. On each accepted `start` while idle, emit a two-beat
16-bit packet with words 0x2211 and 0x0033, in that order. The first beat
contains both bytes. The last beat contains only the low byte. Assert
`tlast` only on the last beat and keep the output stable until `tready`.
Reset is synchronous and active high. Keep the module interface.
