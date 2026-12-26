package funkin.util;

import lime.utils.Float32Array;
import funkin.util.MathUtil;

/**
 * Audio processing helpers for BridgeFilter scripts in Polymod's HScript.
 * Running these loops in HScript is too slow to keep up with the audio stream,
 * so they live here and run at native speed instead.
 * TODO: Probably merge with SoundUtil
 */
@:nullSafety
class DSPUtil
{
  /**
   * Changes the volume smoothly from one gain to another, like a fade in or fade out.
   * If both gains are the same, the volume is just set to that gain.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has.
   * @param from The gain at the first frame.
   * @param to The gain to move towards, reached right after the last frame.
   */
  public static function gainRamp(buffer:Float32Array, frames:Int, channels:Int, from:Float, to:Float):Void
  {
    if (from == to)
    {
      if (from != 1)
      {
        gain(buffer, frames * channels, from);
      }

      return;
    }

    var step = (to - from) / frames;
    var g = from;
    var i = 0;

    for (f in 0...frames)
    {
      for (c in 0...channels)
      {
        buffer[i] *= g;
        i++;
      }

      g += step;
    }
  }

  /**
   * Makes the audio crunchy, similar to quantize but adapts to the current loudness
   * so quiet parts don't turn silent.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has.
   * @param bits The bit depth to crush to, lower is crunchier. eg. 1 - 16
   * @param sampleRate The sample rate in Hz.
   * @param state Remembers the peak level between calls, pass the same array every time.
   */
  public static function crush(buffer:Float32Array, frames:Int, channels:Int, bits:Float, sampleRate:Float, state:Array<Float>):Void
  {
    if (state.length < 1)
    {
      state.push(0);
    }

    var level = state[0];
    var release = Math.exp(-1 / (sampleRate * 0.05));
    var steps = Math.pow(2, Math.max(1, Math.min(16, bits)) - 1);

    for (f in 0...frames)
    {
      var base = f * channels;

      var peak = 0.0;

      for (c in 0...channels)
      {
        var a = Math.abs(buffer[base + c]);

        if (a > peak)
        {
          peak = a;
        }
      }

      level = peak > level ? peak : level * release;

      var scale = level > 0.001 ? level : 0.001;

      for (c in 0...channels)
      {
        var i = base + c;

        buffer[i] = Math.fround(buffer[i] / scale * steps) / steps * scale;
      }
    }

    state[0] = level;
  }

  /**
   * Copies samples from one buffer into another.
   *
   * @param src The buffer to copy from.
   * @param dest The buffer to copy into.
   * @param count How many samples to copy.
   */
  public static function copy(src:Float32Array, dest:Float32Array, count:Int):Void
  {
    for (i in 0...count)
    {
      dest[i] = src[i];
    }
  }

  /**
   * Changes the volume by multiplying every sample by the same amount.
   *
   * @param buffer The samples to modify in place.
   * @param count How many samples to process.
   * @param gain The volume multiplier.
   */
  public static function gain(buffer:Float32Array, count:Int, gain:Float):Void
  {
    for (i in 0...count)
    {
      buffer[i] *= gain;
    }
  }

  /**
   * Makes the audio crunchy by rounding samples to fewer volume levels.
   *
   * @param buffer The samples to modify in place.
   * @param count How many samples to process.
   * @param bits The bit depth to reduce to, lower is crunchier. eg. 1 - 16
   */
  public static function quantize(buffer:Float32Array, count:Int, bits:Float):Void
  {
    var steps = Math.pow(2, Math.max(1, Math.min(16, bits)) - 1);

    for (i in 0...count)
    {
      buffer[i] = Math.fround(buffer[i] * steps) / steps;
    }
  }

  /**
   * Makes the audio lo-fi by lowering the sample rate.
   * Keeps one frame, then repeats it over the next few frames.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has.
   * @param hold How many frames each kept frame lasts, higher is more lo-fi. 1 or lower does nothing.
   * @param state Remembers the kept frame between calls, pass the same array every time.
   */
  public static function sampleHold(buffer:Float32Array, frames:Int, channels:Int, hold:Int, state:Array<Float>):Void
  {
    if (hold <= 1)
    {
      return;
    }

    while (state.length < channels + 1)
    {
      state.push(0);
    }

    var counter = Std.int(state[channels]);

    for (f in 0...frames)
    {
      var base = f * channels;

      if (counter == 0)
      {
        for (c in 0...channels)
        {
          state[c] = buffer[base + c];
        }
      }

      for (c in 0...channels)
      {
        buffer[base + c] = state[c];
      }

      counter = (counter + 1) % hold;
    }

    state[channels] = counter;
  }

  /**
   * Makes the audio distorted by smoothly squashing loud parts.
   * Full volume stays at full volume, so the peaks don't get louder.
   *
   * @param buffer The samples to modify in place.
   * @param count How many samples to process.
   * @param amount How hard to distort, higher is grittier. Below 0.0001 does nothing.
   */
  public static function drive(buffer:Float32Array, count:Int, amount:Float):Void
  {
    if (amount < 0.0001)
    {
      return;
    }

    var norm = 1 / MathUtil.tanh(amount);

    for (i in 0...count)
    {
      buffer[i] = MathUtil.tanh(buffer[i] * amount) * norm;
    }
  }
}
