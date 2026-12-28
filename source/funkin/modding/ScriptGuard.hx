package funkin.modding;

import funkin.ui.mainmenu.MainMenuState;
import haxe.CallStack;
import funkin.ui.transition.Transition;

/**
 * Guards the game against errors thrown by scripts, so scripts can be stopped without crashing the game.
 * (for cppia)
 */
class ScriptGuard
{
  static final brokenClasses:Map<String, Bool> = new Map<String, Bool>();
  static final brokenObjects:haxe.ds.ObjectMap<Dynamic, Bool> = new haxe.ds.ObjectMap<Dynamic, Bool>();
  public static var brokenCount(default, null):Int = 0;
  public static var lastStack(default, null):String = '';
  static final NEW_LINE:String = String.fromCharCode(10);

  /**
   * Every frame with the class it belongs to, which the usual stack string leaves out.
   */
  static function describe(stack:Array<StackItem>):String
  {
    var lines:Array<String> = [];

    for (item in stack)
    {
      switch (item)
      {
        case Method(c, f):
          lines.push('  $c.$f()');
        case FilePos(Method(c, f), file, line):
          lines.push('  $c.$f() at $file#$line');
        case FilePos(_, file, line):
          lines.push('  $file#$line');
        default:
          lines.push('  $item');
      }
    }

    return lines.join('\n');
  }

  public static function clear():Void
  {
    if (brokenCount == 0) return;

    brokenClasses.clear();
    brokenObjects.clear();
    brokenCount = 0;
  }

  public static function isBroken(target:Dynamic):Bool
  {
    if (brokenCount == 0 || target == null) return false;
    if (brokenObjects.exists(target)) return true;

    var scriptName:Null<String> = scriptClassNameOf(target);
    if (scriptName != null && brokenClasses.exists(scriptName)) return true;

    var name:Null<String> = classNameOf(target);
    if (name != null && brokenClasses.exists(name)) return true;

    return false;
  }

  public static function run(target:Dynamic, context:String, body:Void->Void):Void
  {
    if (brokenCount > 0 && isBroken(target)) return;

    try
    {
      body();
    }
    catch (e:Dynamic)
    {
      handle(e, context, target);
    }
  }

  public static function get<T>(target:Dynamic, context:String, body:Void->T, fallback:T):T
  {
    if (brokenCount > 0 && isBroken(target)) return fallback;

    try
    {
      return body();
    }
    catch (e:Dynamic)
    {
      handle(e, context, target);
      return fallback;
    }
  }

  public static function handle(error:Dynamic, context:String, ?target:Dynamic):Bool
  {
    var stack:Array<StackItem> = [];

    try
    {
      stack = CallStack.exceptionStack(true);
    }
    catch (_:Dynamic)
    {
    }

    lastStack = describe(stack);

    var frame:Null<ScriptFrame> = findScriptFrame(stack);

    // Only a script can be a culprit.
    var culprit:Null<String> = frame != null ? frame.cls : scriptNameOf(target) ?? scriptClassNameOf(target);

    if (target != null && !brokenObjects.exists(target))
    {
      brokenObjects.set(target, true);
      brokenCount++;
    }

    if (culprit == null)
    {
      if (target == null) return false;

      // If culprit is null, the exception was thrown by an engine class.
      if (!brokenObjects.exists(target))
      {
        report('An instance of ${classNameOf(target)}', frame, context, error, stack, target);
      }
      return true;
    }

    if (brokenClasses.exists(culprit)) return true;

    brokenClasses.set(culprit, true);
    brokenCount++;

    freezeInstances(culprit);
    report('Script "$culprit"', frame, context, error, stack, target);

    return true;
  }

  static function findScriptFrame(stack:Array<StackItem>):Null<ScriptFrame>
  {
    for (item in stack)
    {
      switch (item)
      {
        case Method(c, f):
          if (c != null && isScriptClass(c)) return {
            cls: c,
            func: f,
            where: null
          };
        case FilePos(Method(c, f), file, line):
          if (c != null && isScriptClass(c)) return {
            cls: c,
            func: f,
            where: '$file#$line'
          };
        default:
      }
    }

    return null;
  }

  static function isScriptClass(name:String):Bool
  {
    #if (hxcpp && POLYMOD_CPPIA)
    return polymod.hscript._internal.types.reference.PolymodCppiaClassReference.isScriptClass(name);
    #else
    return false;
    #end
  }

  static function scriptClass(name:String):Null<Class<Dynamic>>
  {
    #if (hxcpp && POLYMOD_CPPIA)
    return polymod.hscript._internal.types.reference.PolymodCppiaClassReference.resolveScriptClass(name);
    #else
    return null;
    #end
  }

  /**
   * The hscript class that generated the object, if any.
   */
  static function scriptedBy(target:Dynamic):Null<polymod.hscript._internal.types.PolymodScriptClass>
  {
    if (target == null) return null;

    var asc:Dynamic = null;

    try
    {
      asc = Reflect.field(target, '_asc');
    }
    catch (_:Dynamic)
    {
    }

    return Std.isOfType(asc, polymod.hscript._internal.types.PolymodScriptClass) ? cast asc : null;
  }

  /**
   * If the object is a Polymod scripted class object,
   * find the name of its associated scripted class.
   * Otherwise, return null (to exclude non-scripted objects).
   *
   * @param target The object to identify.
   * @return The object's script class, if applicable.
   */
  static function scriptNameOf(target:Dynamic):Null<String>
  {
    var cls:Null<polymod.hscript._internal.types.PolymodScriptClass> = scriptedBy(target);
    return cls == null ? null : cls.fullyQualifiedName;
  }

  /**
   * If the object is a CPPIA-scripted object, return its class name.
   * Otherwise, return null (to exclude non-scripted objects).
   *
   * @param target The object to identify.
   * @return The object's script class, if applicable.
   */
  static function scriptClassNameOf(target:Dynamic):Null<String>
  {
    var name:Null<String> = classNameOf(target);
    return name != null && isScriptClass(name) ? name : null;
  }

  /**
   * Returns a stack trace of the script classes that generated the object, if any.
   */
  static function scriptTrace(target:Dynamic):Null<String>
  {
    var cls:Null<polymod.hscript._internal.types.PolymodScriptClass> = scriptedBy(target);
    if (cls == null) return null;

    var lines:Array<String> = [];
    var current:Dynamic = cls;

    while (Std.isOfType(current, polymod.hscript._internal.types.PolymodScriptClass))
    {
      var script:polymod.hscript._internal.types.PolymodScriptClass = cast current;

      try
      {
        var pos:haxe.PosInfos = @:privateAccess script._interp.posInfos();
        lines.push('  ${script.fullyQualifiedName} at ${pos.fileName}#${pos.lineNumber}');
      }
      catch (_:Dynamic)
      {
        lines.push('  ${script.fullyQualifiedName}');
      }

      current = script.superClass;
    }

    return lines.length == 0 ? null : lines.join(NEW_LINE);
  }

  /**
   * hscript errors know the script and line they came from, so say that instead of the raw throw.
   */
  static function describeError(error:Dynamic):String
  {
    if (Std.isOfType(error, polymod.hscript._internal.types.Expr.Error))
    {
      var err:polymod.hscript._internal.types.Expr.Error = cast error;
      return polymod.hscript._internal.tools.Printer.errorToString(err, true);
    }

    return Std.string(error);
  }

  static function classNameOf(target:Dynamic):Null<String>
  {
    if (target == null) return null;

    var cls:Null<Class<Dynamic>> = Type.getClass(target);
    return cls == null ? null : Type.getClassName(cls);
  }

  static function freezeInstances(clsName:String):Void
  {
    try
    {
      var cls:Null<Class<Dynamic>> = scriptClass(clsName);
      if (cls == null || flixel.FlxG.state == null) return;

      flixel.FlxG.state.forEachExists(function(basic:flixel.FlxBasic)
      {
        if (!Std.isOfType(basic, cls)) return;

        basic.active = false;
        basic.visible = false;
      }, true);
    }
    catch (_:Dynamic)
    {
    }
  }

  public static function reportUnknown(error:Dynamic, context:String):Void
  {
    var message:String =
      'Something threw during $context and no loaded script could be blamed for it. '
      + 'Exiting to main menu to avoid abnormal results as the frame has been dropped.'
      + NEW_LINE
      + NEW_LINE
      + describeError(error)
      + NEW_LINE
      + lastStack;

    trace(' ERROR '.error() + ' ' + message);
    funkin.util.WindowUtil.showError('Script Exception', message);
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
    funkin.util.WindowUtil.setWindowTitle('Friday Night Funkin\'');
  }

  static function report(culprit:String, frame:Null<ScriptFrame>, context:String, error:Dynamic, stack:Array<StackItem>, ?target:Dynamic):Void
  {
    var where:String = context;

    if (frame != null)
    {
      where = '${frame.cls}.${frame.func ?? "?"}()';
      if (frame.where != null) where += ' (${frame.where})';
      where += ', during $context';
    }

    var stackText:Null<String> = scriptTrace(target);

    if (stackText == null)
    {
      try
      {
        stackText = CallStack.toString(stack);
      }
      catch (_:Dynamic)
      {
        stackText = '';
      }
    }

    var message:String = '$culprit threw at $where, so it has been stopped.\n\n${describeError(error)}\n$stackText';

    polymod.Polymod.error(SCRIPT_RUNTIME_EXCEPTION, message, SCRIPT_RUNTIME);
  }
}

typedef ScriptFrame =
{
  var cls:String;
  var func:Null<String>;
  var where:Null<String>;
}
