package funkin.util;

import lime.utils.Float32Array;

@:nullSafety
class AudioDSPUtil
{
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

  public static function copy(src:Float32Array, dest:Float32Array, count:Int):Void
  {
    for (i in 0...count)
    {
      dest[i] = src[i];
    }
  }

  public static function gain(buffer:Float32Array, count:Int, gain:Float):Void
  {
    for (i in 0...count)
    {
      buffer[i] *= gain;
    }
  }

  public static function quantize(buffer:Float32Array, count:Int, bits:Float):Void
  {
    var steps = Math.pow(2, Math.max(1, Math.min(16, bits)) - 1);

    for (i in 0...count)
    {
      buffer[i] = Math.fround(buffer[i] * steps) / steps;
    }
  }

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

  private static inline function tanh(x:Float):Float
  {
    var c = x > 20 ? 20 : (x < -20 ? -20 : x);

    var e = Math.exp(2 * c);

    return (e - 1) / (e + 1);
  }
}
