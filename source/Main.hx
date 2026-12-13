package;

import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxState;
import funkin.PlayerSettings;
import funkin.ui.FullScreenScaleMode;
import funkin.Preferences;
import funkin.ui.debug.FunkinDebugDisplay;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;

using funkin.util.AnsiUtil;

/**
 * The main class which initializes HaxeFlixel and starts the game in its initial state.
 */
class Main extends Sprite
{
  public static function main():Void
  {
    Lib.current.addChild(new Main());
  }

  public function new()
  {
    super();

    if (stage != null)
    {
      init();
    }
    else
    {
      addEventListener(Event.ADDED_TO_STAGE, init);
    }
  }

  function init(?event:Event):Void
  {
    if (hasEventListener(Event.ADDED_TO_STAGE))
    {
      removeEventListener(Event.ADDED_TO_STAGE, init);
    }

    setupGame();
  }

  /**
   * The debug display at the top left.
   */
  public static var debugDisplay:FunkinDebugDisplay;

  function setupGame():Void
  {
    // addChild gets called by the user settings code.
    debugDisplay = new FunkinDebugDisplay(10, 10, 0xFFFFFF);

    // Add this signal so the player can toggle the debug display using a hotkey.
    FlxG.signals.postUpdate.add(handleDebugDisplayKeys);

    // Add this signal so we can reposition and resize the memory and fps counter.
    FlxG.signals.preUpdate.add(repositionCounters.bind(true));

    // Force a `FunkinCamera` to be the default camera.
    // This allows the blend mode shader to work everywhere.
    untyped FlxG.cameras = new funkin.graphics.FunkinCameraFrontEnd();

    // Use the existent instance of the game,
    // if it doesnt exist just create it as before,
    // should NEVER be the case to create it again though.
    final game:FlxGame = FlxG.game != null ? FlxG.game : funkin.FunkinGame.init();

    #if desktop
    @:privateAccess
    game._startFullscreen = FlxG.stage.window.fullscreen;
    #end

    // FlxG.game._customSoundTray wants just the class, it calls new from
    // create() in there, which gets called when it's added to the stage
    // which is why it needs to be added before addChild(game) here
    @:privateAccess
    game._customSoundTray = funkin.ui.options.FunkinSoundTray;

    addChild(game);

    #if FEATURE_DEBUG_FUNCTIONS
    #if !FLX_NO_DEBUG game.debugger.interaction.addTool(new funkin.util.TrackerToolButtonUtil()); #end
    funkin.util.macro.ConsoleMacro.init();
    #end

    #if !html5
    FlxG.scaleMode = new FullScreenScaleMode();
    #end

    // Reposition and resize the memory and fps counter without lerping.
    repositionCounters(false);

    #if hxcpp_debug_server
    trace('hxcpp_debug_server is enabled! You can now connect to the game with a debugger.');
    #else
    trace('hxcpp_debug_server is disabled! This build does not support debugging.');
    #end
  }

  var bgfxStatsShown:Bool = false;

  function handleDebugDisplayKeys():Void
  {
    if (PlayerSettings.player1.controls == null || !PlayerSettings.player1.controls.check(DEBUG_DISPLAY)) return;

    var nextMode:DebugDisplayMode;

    switch (Preferences.debugDisplay)
    {
      #if lime_bgfx
      case DebugDisplayMode.Off if (bgfxStatsShown):
        bgfxStatsShown = false;
        lime.graphics.bgfx.BGFX.setDebug(0);
        return;
      #end
      case DebugDisplayMode.Off:
        nextMode = DebugDisplayMode.Simple;
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(0);
        #end
      case DebugDisplayMode.Simple:
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(0);
        #end
        nextMode = DebugDisplayMode.Advanced;
      case DebugDisplayMode.Advanced:
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(lime.graphics.bgfx.BGFX.DEBUG_STATS);
        bgfxStatsShown = true;
        #end
        // trace('Render Texture memory: ' + lime.graphics.bgfx.BGFX.getStats().rtMemoryUsed);
        // trace('texture memory: ' + lime.graphics.bgfx.BGFX.getStats().textureMemoryUsed);
        // trace('GPU memory: ' + lime.graphics.bgfx.BGFX.getStats().gpuMemoryUsed);
        nextMode = DebugDisplayMode.Off;
    }

    Preferences.debugDisplay = nextMode;
  }

  function repositionCounters(lerp:Bool):Void
  {
    // Calling this so it gets scaled based on the resolution of the game and device's resolution.
    var scale:Float = Math.max(Math.min(FlxG.stage.stageWidth / FlxG.width, FlxG.stage.stageHeight / FlxG.height), 1);

    if (debugDisplay != null)
    {
      debugDisplay.scaleX = debugDisplay.scaleY = scale;

      if (FlxG.game != null)
      {
        final thypos:Float = Math.max(
          Math.max(FullScreenScaleMode.notchSize.x, FullScreenScaleMode.hasFakeCutouts ? FullScreenScaleMode.cutoutSize.x / 2 : 0),
          10
        );

        if (lerp)
        {
          debugDisplay.x = flixel.math.FlxMath.lerp(debugDisplay.x, thypos, FlxG.elapsed * 3);
        }
        else
        {
          debugDisplay.x = thypos;
        }

        debugDisplay.y = 10 * scale;
      }
    }
  }
}
