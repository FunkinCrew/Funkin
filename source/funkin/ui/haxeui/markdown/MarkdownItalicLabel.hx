package funkin.ui.haxeui.markdown;

import flixel.FlxCamera;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import haxe.ui.backend.flixel.HiResFlxText;
import haxe.ui.components.Label;
import haxe.ui.core.TextDisplay;
import openfl.geom.Matrix;

/**
 * slide to the right
 */
class MarkdownItalicLabel extends Label
{
  public function new()
  {
    super();
  }

  override public function createTextDisplay(text:String = null):TextDisplay
  {
    if (_textDisplay == null)
    {
      super.createTextDisplay(text);

      var old:HiResFlxText = _textDisplay.tf;
      var slanted:SlantedFlxText = new SlantedFlxText();
      slanted.pixelPerfectRender = old.pixelPerfectRender;
      slanted.autoSize = old.autoSize;
      slanted.active = old.active;
      slanted.visible = old.visible;
      slanted.text = old.text;
      remove(old, true);
      old.destroy();
      _textDisplay.tf = slanted;
      add(slanted);
    }
    return _textDisplay;
  }
}

/**
 * Skews the text to the right.
 */
class SlantedFlxText extends HiResFlxText
{
  /**
   * How far the top moves right, per pixel of height.
   */
  public static final SLANT:Float = 0.2;

  static final shear:Matrix = new Matrix();

  override public function isSimpleRender(?camera:FlxCamera):Bool
  {
    return false;
  }

  override function drawFrameComplex(frame:FlxFrame, camera:FlxCamera):Void
  {
    final matrix = this._matrix;
    frame.prepareMatrix(matrix, FlxFrameAngle.ANGLE_0, checkFlipX(), checkFlipY());
    matrix.translate(-origin.x, -origin.y);
    matrix.scale(scale.x, scale.y);

    var drawnHeight:Float = frameHeight * Math.abs(scale.y);
    shear.setTo(1, 0, -SLANT, 1, SLANT * drawnHeight, 0);
    matrix.concat(shear);

    if (bakedRotationAngle <= 0)
    {
      updateTrig();
      if (angle != 0) matrix.rotateWithTrig(_cosAngle, _sinAngle);
    }

    getScreenPosition(_point, camera).subtract(offset);
    _point.add(origin.x, origin.y);
    matrix.translate(_point.x, _point.y);

    if (isPixelPerfectRender(camera))
    {
      matrix.tx = Math.floor(matrix.tx);
      matrix.ty = Math.floor(matrix.ty);
    }

    camera.drawPixels(frame, framePixels, matrix, colorTransform, blend, antialiasing, shader, blendTarget);
  }
}
