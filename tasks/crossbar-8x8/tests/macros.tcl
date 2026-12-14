read_db $::env(BENCH_FINAL_ODB)
set block [ord::get_db_block]
set units [$block getDbUnitsPerMicron]
set outfile [open $::env(BENCH_MACRO_REPORT) w]
set count 0
foreach instance [$block getInsts] {
    if {[[$instance getMaster] getName] ne "fakeram7_256x32"} {
        continue
    }
    set bbox [$instance getBBox]
    set coords {}
    foreach side {xMin yMin xMax yMax} {
        lappend coords [expr {double([$bbox $side]) / $units}]
    }
    puts $outfile [join [list [$instance getName] {*}$coords] "\t"]
    incr count
}
close $outfile
if {$count != 16} {
    error "expected sixteen fakeram7_256x32 instances, found $count"
}
