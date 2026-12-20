import chisel3._
import circt.stage.ChiselStage
import java.nio.file.{Files, Paths}

object Generate extends App {
  val rtl = ChiselStage.emitSystemVerilog(
    new gemmini.DMACommandTracker(4, 1024, UInt(8.W)),
    firtoolOpts = Array("-disable-all-randomization", "-strip-debug-info"))
  Files.writeString(Paths.get("tracker.sv"), rtl)
}
