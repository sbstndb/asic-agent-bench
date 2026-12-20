import chisel3._
import circt.stage.ChiselStage
import java.nio.file.{Files, Paths}
import gemmini._

class IntMesh(n: Int) extends Module {
  val a = IO(Input(UInt((8*n).W)))
  val d = IO(Input(UInt((8*n).W)))
  val valid = IO(Input(UInt(n.W)))
  val prop = IO(Input(UInt(n.W)))
  val y = IO(Output(UInt((20*n).W)))
  val available = IO(Output(UInt(n.W)))
  val mesh = Module(new Mesh(SInt(8.W), SInt(8.W), SInt(20.W), SInt(32.W),
    Dataflow.WS, false, 0, 4, 0, 1, 1, n, n,
    Seq.fill(n)(SInt(16.W)), Seq.fill(n)(SInt(20.W))))
  mesh.io.pipe_en := true.B
  mesh.io.in_b := 0.U.asTypeOf(mesh.io.in_b)
  mesh.io.in_id := 0.U.asTypeOf(mesh.io.in_id)
  mesh.io.in_last := 0.U.asTypeOf(mesh.io.in_last)
  for(i <- 0 until n) {
    mesh.io.in_a(i)(0) := a(8*i+7,8*i).asSInt
    mesh.io.in_d(i)(0) := d(8*i+7,8*i).asSInt
    mesh.io.in_valid(i)(0) := valid(i)
    mesh.io.in_control(i)(0) := 0.U.asTypeOf(mesh.io.in_control(i)(0))
    mesh.io.in_control(i)(0).propagate := prop(i)
    mesh.io.in_control(i)(0).dataflow := 1.U
  }
  y := mesh.io.out_b.asUInt
  available := mesh.io.out_valid.asUInt
}

object Generate extends App {
  def emit(name: String, mod: => RawModule): Unit = {
    val rtl = ChiselStage.emitSystemVerilog(mod,
      firtoolOpts = Array("-disable-all-randomization", "-strip-debug-info"))
    Files.writeString(Paths.get(name+".sv"), rtl)
  }
  emit("dma", new BeatMerger[UInt](128, 64, 128, 512, 16384, 2048, 64, 1, 16, 32, 4))
  emit("bank", new ScratchpadBank(4096,128,1,true,false,false))
  for(n <- Seq(4,16)) emit("mesh"+n, new IntMesh(n))
}
