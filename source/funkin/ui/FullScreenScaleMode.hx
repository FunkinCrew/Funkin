package funkin.ui;

import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.math.FlxPoint;
import flixel.util.FlxAxes;
import flixel.util.FlxHorizontalAlign;
import flixel.util.FlxVerticalAlign;
import flixel.FlxG;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import funkin.util.MathUtil;
import funkin.graphics.FunkinCamera;
#if android
import extension.androidtools.os.Build;
import extension.androidtools.Tools;
#end

class FullScreenScaleMode extends flixel.system.scaleModes.BaseScaleMode
{
  /**
   * The size of the screen cutout (e.g., for notches or camera cutouts).
   */
  public static var cutoutSize:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The position of the notch on the screen.
   */
  public static var notchPosition:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The size of the notch on the screen.
   */
  public static var notchSize:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The size of the game in screen resolution relativly to the initial size.
   * eg: If screen is 1080p and initial size of the game is 1280x720 then this is 1920x1080.
   */
  public static var logicalSize:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The maximum aspect ratio a screen can have.
   */
  public static var maxAspectRatio:FlxPoint = FlxPoint.get(20, 9);

  /**
   * The maximum ratio axis indicating on which axis the black bar will be added.
   */
  public static var maxRatioAxis:FlxAxes = X;

  /**
   * The aspect ratio of the game screen.
   */
  public static var gameRatio:Float = -1;

  /**
   * The size of the game cutout.
   */
  public static var gameCutoutSize:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The position of the notch in game coordinates.
   */
  public static var gameNotchPosition:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The size of the notch in game coordinates.
   */
  public static var gameNotchSize:FlxPoint = FlxPoint.get(0, 0);

  /**
   * The aspect ratio of the window.
   */
  public static var screenRatio:Float = -1;

  /**
   * The scale factor for the window.
   */
  public static var wideScale:FlxPoint = FlxPoint.get(1, 1);

  /**
   * Axis used to determine the ratio (X or Y).
   */
  public static var ratioAxis:FlxAxes = X;

  /**
   * Singleton instance of the `FullScreenScaleMode`.
   */
  public static var instance:FullScreenScaleMode = null;

  /**
   * Whether fullscreen scaling is enabled.
   */
  @:isVar
  public static var enabled(get, set):Bool;

  /**
   * Whether wide fullscreen scaling is supported.
   */
  public static var supported(default, null):Bool = false;

  /**
   * Whether fake cutouts are added to the screen.
   */
  public static var hasFakeCutouts:Bool = false;

  @:noCompletion
  static var cutoutBitmaps:Array<Bitmap> = [null, null];
  @:noCompletion
  static var mustAwait:Bool = false;
  @:noCompletion
  static var awaitedSize:FlxPoint = FlxPoint.get(0, 0);
  @:noCompletion
  static var finishingAwait:Bool = false;

  /**
   * Constructor for `FullScreenScaleMode`.
   *
   * @param enable Whether fullscreen scaling should be enabled by default.
   */
  public function new(enable:Bool = true):Void
  {
    super();

    instance = this;

    // Required so we can check on which axis the game is wide on.
    if (FlxG.stage != null) updateGameSize(FlxG.stage.stageWidth, FlxG.stage.stageHeight);

    enabled = enable;
  }

  /**
   * Measures and adjusts the game layout based on the provided screen width and height.
   * @param Width The width of the screen.
   * @param Height The height of the screen.
   */
  override public function onMeasure(Width:Int, Height:Int):Void
  {
    #if desktop
    if (mustAwait && @:bypassAccessor enabled)
    {
      onMeasureAwait(Width, Height);
    }
    else
    {
      onMeasureInstant(Width, Height);
      mustAwait = true;
    }
    #else
    onMeasureInstant(Width, Height);
    #end
  }

  /**
   * Locks the game to the current aspect ratio and assignes the requested resolution as awaited for later.
   * @param Width The width of the screen.
   * @param Height The height of the screen.
   */
  public function onMeasureAwait(Width:Int, Height:Int):Void
  {
    horizontalAlign = CENTER;
    verticalAlign = CENTER;

    updateGameSize(FlxG.width, FlxG.height);
    updateDeviceSize(Width, Height);
    #if mobile
    updateDeviceNotch(funkin.util.mobile.ScreenUtil.getNotchRect());
    #end
    updateScaleOffset();
    updateGamePosition();

    awaitedSize.set(Width, Height);
  }

  /**
   * Unlock the game resolution and swap into the awaited one.
   */
  public function onMeasurePostAwait():Void
  {
    #if desktop
    if (awaitedSize.x == 0 && awaitedSize.y == 0) return;

    horizontalAlign = enabled ? LEFT : CENTER;
    verticalAlign = enabled ? TOP : CENTER;
    onMeasureInstant(Math.ceil(awaitedSize.x), Math.ceil(awaitedSize.y));
    FlxG.cameras.reset(new FunkinCamera('default'));

    awaitedSize.set(0, 0);
    #end
  }

  /**
   * Instantly apply the measured resolution to the game
   * @param Width The width of the screen.
   * @param Height The height of the screen.
   */
  public function onMeasureInstant(Width:Int, Height:Int):Void
  {
    finishingAwait = true;
    untyped FlxG.width = FlxG.initialWidth;
    untyped FlxG.height = FlxG.initialHeight;

    updateSupported(Width, Height);
    horizontalAlign = enabled ? LEFT : CENTER;
    verticalAlign = enabled ? TOP : CENTER;

    updateGameSize(Width, Height);
    updateDeviceSize(Width, Height);
    updateDeviceCutout(Width, Height);
    #if mobile
    updateDeviceNotch(funkin.util.mobile.ScreenUtil.getNotchRect());
    #end
    updateScaleOffset();
    updateGamePosition();

    adjustGameSize();

    finishingAwait = false;
  }

  /**
   * Add fake cutouts into the screen.
   * Useful for when switching from wide display into 16:9 seamlessly and directly is needed.
   * @param tweenDuration The duration of the tweens that adds the cutout bars. Using 0 will instantly put them on screen.
   * @param ease The function that's used for the tween.
   */
  public static function addCutouts(tweenDuration:Float = 0.0, ?ease:Float->Float):Void
  {
    if (cutoutSize.x == 0 && ratioAxis == X || cutoutSize.y == 0 && ratioAxis == Y)
    {
      return;
    }

    for (i => bitmap in cutoutBitmaps)
    {
      if (bitmap == null)
      {
        var game = FlxG.game;

        cutoutBitmaps[i] = bitmap = new Bitmap(
          new BitmapData(
            (ratioAxis == X ? Math.ceil(cutoutSize.x / 2) : Math.ceil(FlxG.scaleMode.gameSize.x)) + 1,
            (ratioAxis == Y ? Math.ceil(cutoutSize.y / 2) : Math.ceil(FlxG.scaleMode.gameSize.y)) + 1,
            true,
            0xFF000000
          )
        );
        game.parent.addChildAt(bitmap, game.parent.getChildIndex(game) + 1);
      }

      var targetX:Float = 0;
      var targetY:Float = 0;

      if (ratioAxis == X)
      {
        bitmap.x = instance.offset.x + ((i == 0) ? -bitmap.width - 1 : FlxG.scaleMode.gameSize.x + 1);
        targetX = instance.offset.x + ((i == 0) ? -1 : FlxG.scaleMode.gameSize.x - bitmap.width + 1);
        bitmap.y = 0;
        targetY = 0;
      }
      else
      {
        bitmap.x = 0;
        targetX = 0;
        bitmap.y = instance.offset.y + ((i == 0) ? -bitmap.height - 1 : FlxG.scaleMode.gameSize.y + 1);
        targetY = instance.offset.y + ((i == 0) ? -1 : FlxG.scaleMode.gameSize.y - bitmap.height + 1);
      }

      bitmap.alpha = 0;

      if (tweenDuration > 0.0)
      {
        FlxTween.tween(bitmap, {
          x: targetX,
          y: targetY,
          alpha: 1
        }, tweenDuration, {
          ease: ease ?? FlxEase.linear
        });
      }
      else
      {
        bitmap.x = targetX;
        bitmap.y = targetY;
        bitmap.alpha = 1;
      }
    }
    hasFakeCutouts = true;
  }

  /**
   * Remove the fake cutouts from the screen.
   * Used to go back from 16:9 into widescreen seamlessly and directly when needed.
   * @param tweenDuration The duration of the tweens that remove the cutout bars. Using 0 will instantly put them off screen.
   * @param ease The function that's used for the tween.
   */
  public static function removeCutouts(tweenDuration:Float = 0.0, ?ease:Float->Float):Void
  {
    for (i => bitmap in cutoutBitmaps)
    {
      if (bitmap == null)
      {
        trace(' WARNING '.bg_yellow().bold() + " Tried to remove a cutout bar but there don't seem to be any.");
        continue;
      }

      var targetX:Float = (ratioAxis == Y) ? -1 : instance.offset.x + ((i == 0) ? -bitmap.width - 1 : FlxG.scaleMode.gameSize.x + 1);
      var targetY:Float = (ratioAxis == X) ? -1 : instance.offset.y + ((i == 0) ? -bitmap.height - 1 : FlxG.scaleMode.gameSize.y + 1);

      if (tweenDuration > 0.0)
      {
        FlxTween.tween(bitmap, {
          x: targetX,
          y: targetY,
          alpha: 0
        }, tweenDuration, {
          ease: ease ?? FlxEase.linear
        });
      }
      else
      {
        bitmap.x = targetX;
        bitmap.y = targetY;
        bitmap.alpha = 0;
      }
    }
    hasFakeCutouts = false;
  }

  function updateDeviceCutout(Width:Int, Height:Int):Void
  {
    if (enabled)
    {
      cutoutSize.x = ratioAxis == X ? Math.ceil(Width - logicalSize.x) : 0;
      cutoutSize.y = ratioAxis == Y ? Math.ceil(Height - logicalSize.y) : 0;
      gameCutoutSize.copyFrom(cutoutSize);
      gameCutoutSize /= logicalSize.x / FlxG.initialWidth;
    }
    else
    {
      cutoutSize.set(0, 0);
      gameCutoutSize.set(0, 0);
    }
  }

  override public function updateGameSize(Width:Int, Height:Int):Void
  {
    gameRatio = FlxG.width / FlxG.height;
    screenRatio = Width / Height;
    ratioAxis = screenRatio < gameRatio ? FlxAxes.Y : FlxAxes.X;

    logicalSize.set(Width, Height);

    if (ratioAxis == FlxAxes.Y)
    {
      gameSize.x = Width;
      logicalSize.y = Math.ceil(gameSize.x / gameRatio);
      gameSize.y = enabled ? Height : logicalSize.y;
    }
    else
    {
      gameSize.y = Height;
      logicalSize.x = Math.ceil(gameSize.y * gameRatio);
      gameSize.x = enabled ? Width : logicalSize.x;
    }
  }

  override public function updateScaleOffset():Void
  {
    if (finishingAwait)
    {
      scale.x = ratioAxis == X ? logicalSize.x / FlxG.width : deviceSize.x / FlxG.width;
      scale.y = ratioAxis == Y ? logicalSize.y / FlxG.height : deviceSize.y / FlxG.height;
    }
    else
    {
      scale.x = deviceSize.x / FlxG.width;
      scale.y = deviceSize.y / FlxG.height;

      if (scale.x > scale.y)
      {
        scale.x = scale.y;
      }
      else
      {
        scale.y = scale.x;
      }
    }
    updateOffsetX();
    updateOffsetY();
  }

  override function updateOffsetX():Void
  {
    offset.x = switch (horizontalAlign)
    {
      case FlxHorizontalAlign.LEFT:
        0;
      case FlxHorizontalAlign.CENTER:
        Math.ceil((deviceSize.x - (gameSize.x #if desktop * (finishingAwait ? 1 : scale.x) #end)) * 0.5);
      case FlxHorizontalAlign.RIGHT:
        deviceSize.x - gameSize.x;
    }
  }

  override function updateOffsetY():Void
  {
    offset.y = switch (verticalAlign)
    {
      case FlxVerticalAlign.TOP:
        0;
      case FlxVerticalAlign.CENTER:
        Math.ceil((deviceSize.y - (gameSize.y #if desktop * (finishingAwait ? 1 : scale.y) #end)) * 0.5);
      case FlxVerticalAlign.BOTTOM:
        deviceSize.y - gameSize.y;
    }
  }

  #if mobile
  private function updateDeviceNotch(notch:openfl.geom.Rectangle):Void
  {
    notchPosition.set(enabled ? notch.x : 0, enabled ? notch.y : 0);
    notchSize.set(enabled ? notch.width : 0, enabled ? notch.height : 0);

    final scale:Float = deviceSize.y / lime.system.System.getDisplay(0).currentMode.height;
    notchPosition *= scale;
    notchSize *= scale;

    gameNotchPosition.copyFrom(notchPosition);
    gameNotchSize.copyFrom(notchSize);

    final scale:Float = logicalSize.x / FlxG.initialWidth;
    if (Math.ceil(logicalSize.x) > FlxG.initialWidth)
    {
      gameNotchPosition /= scale;
      gameNotchSize /= scale;
    }
    else
    {
      gameNotchPosition *= scale;
      gameNotchSize *= scale;
    }
  }
  #end

  public function reset():Void
  {
    cutoutSize.set(0, 0);
    gameCutoutSize.set(0, 0);
    notchSize.set(0, 0);
    gameNotchSize.set(0, 0);
    notchPosition.set(0, 0);
    gameNotchPosition.set(0, 0);
  }

  function adjustGameSize():Void
  {
    if ((cutoutSize.x > 0 || cutoutSize.y > 0) && enabled)
    {
      if (ratioAxis == Y)
      {
        var gameHeight:Float = gameSize.y / scale.y;

        #if desktop
        if (MathUtil.gcd(FlxG.width, Math.ceil(gameHeight)) == 1 || maxRatioAxis != ratioAxis)
        {
          gameSize.y -= cutoutSize.y;
          offset.y = Math.ceil((deviceSize.y - gameSize.y) * 0.5);
          updateGamePosition();
          reset();
          return;
        }
        #end

        if (gameHeight / FlxG.width > maxAspectRatio.y / maxAspectRatio.x && maxRatioAxis.y)
        {
          var oldGameHeight = gameSize.y;
          gameHeight = ((gameSize.x / scale.x) / maxAspectRatio.x) * maxAspectRatio.y;
          gameSize.y = gameHeight * scale.y;

          var sizeDifference:Float = oldGameHeight - gameSize.y;
          var scale:Float = logicalSize.y / FlxG.initialHeight;
          cutoutSize.set(0, cutoutSize.y - sizeDifference);
          gameCutoutSize.copyFrom(cutoutSize);
          gameCutoutSize /= scale;

          notchSize.y = Math.max(0, notchSize.y - sizeDifference);
          gameNotchSize.y = notchSize.y / scale;

          offset.y = Math.ceil((deviceSize.y - gameSize.y) * 0.5);
          updateGamePosition();
        }

        untyped FlxG.height = Math.ceil(gameHeight);

        wideScale.set(1, FlxG.height / FlxG.initialHeight);
      }
      else
      {
        var gameWidth:Float = gameSize.x / scale.x;

        #if desktop
        if (MathUtil.gcd(Math.ceil(gameWidth), FlxG.height) == 1 || maxRatioAxis != ratioAxis)
        {
          gameSize.x -= cutoutSize.x;
          offset.x = Math.ceil((deviceSize.x - gameSize.x) * 0.5);
          updateGamePosition();
          reset();
          return;
        }
        #end

        if (gameWidth / FlxG.height > maxAspectRatio.x / maxAspectRatio.y && maxRatioAxis.x)
        {
          var oldGameWidth = gameSize.x;
          gameWidth = ((gameSize.y / scale.y) / maxAspectRatio.y) * maxAspectRatio.x;
          gameSize.x = gameWidth * scale.x;

          var sizeDifference:Float = oldGameWidth - gameSize.x;
          var scale:Float = logicalSize.x / FlxG.initialWidth;
          cutoutSize.set(cutoutSize.x - sizeDifference, 0);
          gameCutoutSize.copyFrom(cutoutSize);
          gameCutoutSize /= scale;

          notchSize.x = Math.max(0, notchSize.x - sizeDifference);
          gameNotchSize.x = notchSize.x / scale;

          offset.x = Math.ceil((deviceSize.x - gameSize.x) * 0.5);
          updateGamePosition();
        }

        untyped FlxG.width = Math.ceil(gameWidth);

        wideScale.set(FlxG.width / FlxG.initialWidth, 1);
      }
    }
  }

  function updateSupported(Width:Int, Height:Int):Bool
  {
    final gameRatio:Float = FlxG.initialWidth / FlxG.initialHeight;
    final screenRatio:Float = Width / Height;

    supported = (screenRatio >= gameRatio) #if android && (VERSION.SDK_INT >= VERSION_CODES.P || Tools.isTablet()) #end;

    return supported;
  }

  @:noCompletion
  static function set_enabled(v:Bool):Bool
  {
    enabled = v;

    if (instance != null)
    {
      mustAwait = false;
      instance.horizontalAlign = enabled ? LEFT : CENTER;
      instance.verticalAlign = enabled ? TOP : CENTER;
      instance.onMeasure(FlxG.stage.stageWidth, FlxG.stage.stageHeight);

      FlxG.signals.gameResized.dispatch(FlxG.stage.stageWidth, FlxG.stage.stageHeight);
    }

    return enabled;
  }

  @:noCompletion
  static function get_enabled():Bool
  {
    return supported ? enabled : false;
  }
}
