package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;
import funkin.assets.Assets;
import funkin.assets.Paths;

class PixelShader extends FlxRuntimeShader
{
  public var pixelIntensity(default, set):Int = 1;

  function set_pixelIntensity(v:Int):Int
  {
    this.setInt("pixelization", v);
    pixelIntensity = v;
    return v;
  }

  public function new()
  {
    super(Assets.getText(Paths.frag('ui/shaders/pixel')));
    pixelIntensity = 1;
  }
}
