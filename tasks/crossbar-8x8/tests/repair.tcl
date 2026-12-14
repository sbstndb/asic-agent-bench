# High pin count requires more input hold buffers than the ORFS default.
rename repair_timing_helper default_repair_timing_helper
proc repair_timing_helper {args} {
    default_repair_timing_helper -max_buffer_percent 55 {*}$args
}
