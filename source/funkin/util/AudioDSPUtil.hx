package funkin.util;

import lime.utils.Float32Array;

/**
 * Utilities for working with the `BridgeFilter` in Polymod's HScript.
 * Interpreting these functions in HScript costs too much.
 * These methods help performing them in native speeds.
 */
@:nullSafety
class AudioDSPUtil
{
  /**
   * Fades the volume smoothly from one gain to another, like a fade in or fade out.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has (1 = mono, 2 = stereo).
   * @param from The starting gain (1 = unchanged, 0 = silent).
   * @param to The gain to move towards.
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
   * Makes the audio crunchy like `quantize`, but adapts to the current loudness so quiet parts don't turn silent.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has (1 = mono, 2 = stereo).
   * @param bits The bit depth to crush to (1 to 16), lower is crunchier.
   * @param sampleRate The sample rate in Hz, for example 44100.
   * @param state Remembers the peak level between calls, pass the same array every time (uses `state[0]`).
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
   * @param count How many samples to copy (not frames).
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
   * @param count How many samples to process (not frames).
   * @param gain The volume multiplier (1 = unchanged, 0 = silent, 2 = double).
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
   * @param count How many samples to process (not frames).
   * @param bits The bit depth to reduce to (1 to 16), lower is crunchier.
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
   * Makes the audio lo-fi by keeping one frame and repeating it for the next few frames.
   *
   * @param buffer The interleaved samples to modify in place.
   * @param frames How many frames to process.
   * @param channels How many channels the buffer has (1 = mono, 2 = stereo).
   * @param hold How many frames each kept frame is repeated for (1 or lower does nothing).
   * @param state Remembers the held samples and counter between calls, pass the same array every time (uses `channels + 1` slots).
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
   * Adds distortion by softly rounding off loud peaks, without making the sound much louder.
   *
   * @param buffer The samples to modify in place.
   * @param count How many samples to process (not frames).
   * @param amount How hard to distort, higher is grittier (below 0.0001 does nothing).
   */
  public static function drive(buffer:Float32Array, count:Int, amount:Float):Void
  {
    if (amount < 0.0001)
    {
      return;
    }

    var norm = 1 / tanh(amount);

    for (i in 0...count)
    {
      buffer[i] = tanh(buffer[i] * amount) * norm;
    }
  }

  /**
   * Squashes any number into the range -1 to 1 with a smooth S-curve, clamping the input to avoid `NaN`.
   *
   * @param x The number to run through the curve.
   * @return A value between -1 and 1.
   */
  private static inline function tanh(x:Float):Float
  {
    var c = x > 20 ? 20 : (x < -20 ? -20 : x);

    var e = Math.exp(2 * c);

    return (e - 1) / (e + 1);
  }
}
