package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;

@:nullSafety
class ColorblindShader extends FlxRuntimeShader
{
  static final FRAGMENT_SOURCE:String = "
    #pragma header

    uniform float uMode;
    uniform float uStrength;
    uniform float uSimulate;

    vec3 simulate(vec3 c)
    {
      if (uMode < 1.5)
      {
        return vec3(
          dot(c, vec3(0.152286, 1.052583, -0.204868)),
          dot(c, vec3(0.114503, 0.786281, 0.099216)),
          dot(c, vec3(-0.003882, -0.048116, 1.051998)));
      }

      if (uMode < 2.5)
      {
        return vec3(
          dot(c, vec3(0.367322, 0.860646, -0.227968)),
          dot(c, vec3(0.280085, 0.672501, 0.047413)),
          dot(c, vec3(-0.011820, 0.042940, 0.968881)));
      }

      return vec3(
        dot(c, vec3(1.255528, -0.076749, -0.178779)),
        dot(c, vec3(-0.078411, 0.930809, 0.147602)),
        dot(c, vec3(0.004733, 0.691367, 0.303900)));
    }

    vec3 redistribute(vec3 e)
    {
      if (uMode < 2.5) return vec3(0.0, 0.7 * e.r + e.g, 0.7 * e.r + e.b);

      return vec3(e.r + 0.7 * e.b, e.g + 0.7 * e.b, 0.0);
    }

    void main()
    {
      vec4 color = texture2D(bitmap, openfl_TextureCoordv);

      if (uMode < 0.5 || color.a <= 0.0)
      {
        gl_FragColor = color;
        return;
      }

      vec3 linearColor = pow(clamp(color.rgb / color.a, 0.0, 1.0), vec3(2.2));
      vec3 simulated = clamp(simulate(linearColor), 0.0, 1.0);
      vec3 result;

      if (uSimulate > 0.5)
      {
        result = mix(linearColor, simulated, uStrength);
      }
      else
      {
        result = clamp(linearColor + redistribute(linearColor - simulated) * uStrength, 0.0, 1.0);
      }

      gl_FragColor = vec4(pow(result, vec3(1.0 / 2.2)) * color.a, color.a);
    }
  ";

  public function new()
  {
    super(FRAGMENT_SOURCE);
  }

  public function setSettings(mode:Int, strength:Float, simulate:Bool):Void
  {
    this.setFloat('uMode', mode);
    this.setFloat('uStrength', strength);
    this.setFloat('uSimulate', simulate ? 1 : 0);
  }
}
