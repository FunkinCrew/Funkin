package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.system.FlxAssets.FlxShader;

/**
 * Draws a dither of dots over selected sprites.
 */
class AssetEditorSelectionShader extends FlxShader
{
  /**
   * How big each dot is, in pixels of the window.
   */
  static final DOT_SIZE:Float = 2.0;

  var lastScale:Float = -1;

  @:glFragmentSource('
    #pragma header

    uniform float dotScale;
    uniform float strength;
    uniform bool onlyDots;

    void main()
    {
      // As an overlay only the dots are drawn. Otherwise the sprite is drawn with them on it.
      vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
      vec2 cell = floor(gl_FragCoord.xy * dotScale);
      float onDot = mod(cell.x + cell.y, 2.0);
      if (color.a <= 0.0 || onDot < 0.5)
      {
        gl_FragColor = onlyDots ? vec4(0.0) : color;
        return;
      }
      // Colors are premultiplied, so find the straight color to pick dots that show on it.
      vec3 straight = color.rgb / color.a;
      float luminance = dot(straight, vec3(0.299, 0.587, 0.114));
      vec3 target = mix(vec3(1.0), vec3(0.0), step(0.5, luminance));
      if (onlyDots)
      {
        float coverage = color.a * strength;
        gl_FragColor = vec4(target * coverage, coverage);
      }
      else
      {
        gl_FragColor = vec4(mix(straight, target, strength) * color.a, color.a);
      }
    }
  ')
  /**
   * @param overlay Whether this only draws the dots, over a copy of the sprite on the screen.
   *   Otherwise it draws the sprite with the dots on it, inside the game view.
   */
  public function new(overlay:Bool = true)
  {
    super();
    onlyDots.value = [overlay];
    // A dot is always this many pixels of the window.
    dotScale.value = [1.0 / DOT_SIZE];
    strength.value = [0.45];
  }

  /**
   * Keep the dots the same size on screen when drawn inside the game view.
   * @param screenPixelsPerTexel How many pixels of the window one pixel of the game view covers.
   */
  public function setScreenScale(screenPixelsPerTexel:Float):Void
  {
    var texelsPerDot:Float = Math.max(1, Math.round(DOT_SIZE / screenPixelsPerTexel));
    var scale:Float = 1.0 / texelsPerDot;
    if (scale == lastScale) return;
    lastScale = scale;
    dotScale.value = [scale];
  }
}
#end
