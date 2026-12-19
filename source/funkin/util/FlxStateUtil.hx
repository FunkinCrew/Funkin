package funkin.util;

import flixel.FlxState;
import flixel.FlxSubState;
import funkin.ui.transition.Transition.FlxTransition;
import funkin.ui.transition.loading.LoadingState;
import funkin.ui.IAsyncState;
import funkin.ui.MusicBeatState;
import funkin.ui.MusicBeatSubState;
import funkin.ui.transition.NextSubState;
import funkin.util.MainThreadQueue;
import funkin.util.tasks.TaskHandler;

/**
 * Utility class for working with FlxState.
 */
@:nullSafety
class FlxStateUtil
{
  /**
   * Determine if the given FlxState is an FlxSubState.
   * @param state The state to evaluate.
   * @return Whether the state is a substate.
   */
  public static function isSubState(state:FlxState):Bool
  {
    return Std.isOfType(state, FlxSubState);
  }

  /**
   * Determine if the given FlxState is a Transition.
   * @param state The state to evaluate.
   * @return Whether the state is a transition.
   */
  public static function isTransition(state:FlxState):Bool
  {
    return Std.isOfType(state, FlxTransition);
  }

  /**
   * Determine if the given FlxState is a LoadingState.
   * @param state The state to evaluate.
   * @return Whether the state is a transition.
   */
  public static function isLoadingState(state:FlxState):Bool
  {
    return Std.isOfType(state, LoadingState);
  }

  /**
   * Determine whether the target state has a valid substate.
   * @param state The state to query.
   * @param ignoreTransitions If `true`, only return true if the substate is not a transition.
   * @return Whether the state has a substate.
   */
  public static function hasSubState(state:FlxState, ?ignoreTransitions:Bool = true):Bool
  {
    @:privateAccess
    {
      var hasSubState:Bool = (state._requestedSubState != null) || (state.subState != null && !state._requestSubStateReset);
      if (!hasSubState) return false;

      var subState:FlxSubState = state._requestedSubState ?? state.subState;

      if (ignoreTransitions && isTransition(subState)) return false;

      return true;
    }
  }

  /**
   * Get the topmost state or substate of a given state.
   * @param state The state to get the topmost state or substate of.
   * @param ignoreTransitions Whether to ignore Transition substates.
   * @return The topmost state or substate of the given state.
   */
  public static function getTopmostState(state:FlxState, ?ignoreTransitions:Bool = true):FlxState
  {
    while (hasSubState(state, ignoreTransitions))
    {
      @:privateAccess
      state = state._requestedSubState ?? state.subState;
    }
    return state;
  }

  /**
   * Get the topmost substate of a given state.
   * @param state The state to get the topmost substate of.
   * @param ignoreTransitions Whether to ignore Transition substates.
   * @return The topmost substate of the given state, or null if the given state has no substate.
   */
  public static function getTopmostSubState(state:FlxState, ?ignoreTransitions:Bool = true):Null<FlxSubState>
  {
    if (!hasSubState(state, ignoreTransitions))
    {
      return null;
    }

    @:privateAccess
    {
      var subState:FlxSubState = state._requestedSubState ?? state.subState;
      while (hasSubState(subState, ignoreTransitions))
      {
        subState = subState._requestedSubState ?? subState.subState;
      }
      return subState;
    }
  }

  /**
   * Open a substate on top of the topmost state or substate.
   * @param subState The substate to switch to.
   * @param targetState The target state to open the substate on. Defaults to the current state.
   */
  public static function openSubStateAtTop(subState:FlxSubState, ?targetState:FlxState):Void
  {
    if (targetState == null)
    {
      targetState = FlxG.state;
    }

    var topmostState:FlxState = getTopmostState(targetState, true);

    @:privateAccess
    var currentSubState:Null<FlxSubState> = topmostState?._requestedSubState ?? topmostState?.subState;
    if (currentSubState != null && currentSubState == subState)
    {
      // No need to do anything.
      return;
    }

    // Then, open the substate on top of that.
    topmostState.openSubState(subState);
  }

  /**
   * Close the topmost substate of a given state.
   * @param state The state to get the topmost substate of and close.
   * @param ignoreTransitions Whether to ignore Transition substates.
   */
  public static function closeSubStateAtTop(state:FlxState, ?ignoreTransitions:Bool = true):Void
  {
    var topmostSubState:Null<FlxSubState> = getTopmostSubState(state, ignoreTransitions);

    if (topmostSubState == null)
    {
      if (isSubState(state))
      {
        // If the targeted state IS itself a substate, close that.
        var subState:FlxSubState = cast state;
        subState.close();
      }
      else
      {
        // No sub-state to close.
      }
    }
    else
    {
      topmostSubState.close();
    }
  }

  public static function cancelTransitionAtTop(state:FlxState):Bool
  {
    var topmostSubState:Null<FlxSubState> = getTopmostSubState(state, false);

    if (topmostSubState == null)
    {
      if (isTransition(state))
      {
        var transition:FlxTransition = cast state;
        @:privateAccess @:nullSafety(Off) transition.finishCallback = null;
        transition.close();
        return true;
      }
      return false;
    }

    if (isTransition(topmostSubState))
    {
      @:nullSafety(Off)
      var transition:FlxTransition = cast topmostSubState;
      @:privateAccess @:nullSafety(Off) transition.finishCallback = null;
      transition.close();
      return true;
    }

    if (Std.isOfType(topmostSubState, funkin.ui.transition.loading.LoadingState))
    {
      var loadingState:funkin.ui.transition.loading.LoadingState = cast topmostSubState;
      loadingState.cancelTransition();
      return true;
    }

    return false;
  }

  /**
   * Close the topmost substate of a given state, if it is a Transition.
   * @param state The state to get the topmost substate of and close.
   */
  public static function closeTransitionAtTop(state:FlxState):Void
  {
    var topmostSubState:Null<FlxSubState> = getTopmostSubState(state, false);

    if (topmostSubState == null)
    {
      if (isTransition(state))
      {
        var transition:FlxTransition = cast state;
        transition.close();
      }
      else
      {
        trace('No transition found to close...');
      }
    }
    else
    {
      if (isTransition(topmostSubState))
      {
        var transition:FlxTransition = cast topmostSubState;
        transition.close();
      }
      else
      {
        trace('No transition found to close...');
      }
    }
  }

  static function prepareSubState(subState:FlxSubState,
    asyncPreparation:Bool,
    onComplete:Void->Void,
    ?onPrepared:Void->Void,
    ?onPrepareError:Dynamic->Void):Void
  {
    var shouldCallCreateAsync:Bool = !isLoadingState(subState) && Std.isOfType(subState, IAsyncState);
    var preparedSubState:Null<FlxSubState> = subState;
    var completeCallback:Null<Void->Void> = onComplete;
    var preparedCallback:Null<Void->Void> = onPrepared;
    var errorCallback:Null<Dynamic->Void> = onPrepareError;

    function releaseReferences():Void
    {
      preparedSubState = null;
      completeCallback = null;
      preparedCallback = null;
      errorCallback = null;
    }

    function finishPreparation():Void
    {
      var callback:Null<Void->Void> = preparedCallback;
      preparedCallback = null;
      if (callback != null) callback();
      callback = null;

      callback = completeCallback;
      completeCallback = null;
      if (callback != null) callback();
      callback = null;

      releaseReferences();

      #if cpp
      MainThreadQueue.defer(() -> MemoryUtil.collect(true));
      #end
    }

    function failPreparation(error:Dynamic):Void
    {
      MainThreadQueue.defer(() ->
      {
        var failedSubState:Null<FlxSubState> = preparedSubState;
        var callback:Null<Dynamic->Void> = errorCallback;
        releaseReferences();

        if (failedSubState != null) failedSubState.destroy();
        if (callback != null) callback(error);
        else
          FlxG.log.error('createAsync failed for substate: ' + error);
      });
    }

    if (!shouldCallCreateAsync)
    {
      finishPreparation();
      return;
    }

    if (!asyncPreparation)
    {
      try
      {
        cast(subState, IAsyncState).createAsync();
      }
      catch (error:Dynamic)
      {
        var callback:Null<Dynamic->Void> = errorCallback;
        releaseReferences();
        subState.destroy();
        if (callback != null) callback(error);
        else
          FlxG.log.error('createAsync failed for substate: ' + error);
        return;
      }

      finishPreparation();
      return;
    }

    TaskHandler.performSimpleTask(() ->
    {
      var stateToPrepare:Null<FlxSubState> = preparedSubState;
      if (stateToPrepare != null) cast(stateToPrepare, IAsyncState).createAsync();
      return true;
    }).onComplete((_) -> MainThreadQueue.defer(finishPreparation)).onError(failPreparation);
  }

  public static function openSubState(nextSubState:NextSubState, asyncPreparation:Bool, ?onPrepared:Void->Void, ?onPrepareError:Dynamic->Void):Void
  {
    var substateInstance:FlxSubState = nextSubState.createInstance();
    var rootState:FlxState = FlxG.state;
    var previousTopSubState:Null<FlxSubState> = getTopmostSubState(rootState, false);
    if (previousTopSubState == substateInstance)
    {
      if (onPrepareError != null) onPrepareError('The requested substate is already active.');
      return;
    }

    var loadingSubState:Null<FlxSubState> = previousTopSubState != null && isLoadingState(previousTopSubState) ? previousTopSubState : null;

    var targetParent:Null<FlxState> = null;
    @:privateAccess
    {
      targetParent = loadingSubState != null ? loadingSubState._parentState : getTopmostState(rootState, true);
    }

    if (targetParent == null)
    {
      substateInstance.destroy();
      if (onPrepareError != null) onPrepareError('Could not resolve the parent state for the requested substate.');
      return;
    }

    var parentState:FlxState = targetParent;

    var failPreparation = (error:String) ->
    {
      substateInstance.destroy();
      if (onPrepareError != null) onPrepareError(error);
    };

    prepareSubState(substateInstance, asyncPreparation, () ->
    {
      if (FlxG.state != rootState)
      {
        failPreparation('The root state changed while preparing the requested substate.');
        return;
      }

      if (getTopmostSubState(rootState, false) != previousTopSubState)
      {
        failPreparation('The active substate changed while preparing the requested substate.');
        return;
      }

      if (loadingSubState != null)
      {
        @:privateAccess
        if (loadingSubState._parentState != parentState)
        {
          failPreparation('The loading substate was detached from its parent.');
          return;
        }

        // MY FUCKING GOD DO NOT KILL ME PLEASE
        if (Std.isOfType(parentState, MusicBeatState))
        {
          cast(parentState, MusicBeatState).replaceSubStateForTransition(substateInstance);
        }
        else if (Std.isOfType(parentState, MusicBeatSubState))
        {
          cast(parentState, MusicBeatSubState).replaceSubStateForTransition(substateInstance);
        }
        else
        {
          parentState.openSubState(substateInstance);
        }
      }
      else
      {
        if (getTopmostState(rootState, true) != parentState)
        {
          failPreparation('The target parent changed while preparing the requested substate.');
          return;
        }

        parentState.openSubState(substateInstance);
      }
    }, onPrepared, onPrepareError);
  }

  public static function switchSubState(nextSubState:NextSubState, asyncPreparation:Bool, ?onPrepared:Void->Void, ?onPrepareError:Dynamic->Void):Void
  {
    var rootState:FlxState = FlxG.state;
    var previousTopSubState:Null<FlxSubState> = getTopmostSubState(rootState, false);
    var targetParent:Null<FlxState> = null;

    @:privateAccess
    {
      targetParent = previousTopSubState != null ? previousTopSubState._parentState : getTopmostState(rootState, true);
    }

    if (targetParent == null)
    {
      if (onPrepareError != null) onPrepareError('Could not resolve the parent state for the requested substate.');
      return;
    }
    var parentState:FlxState = targetParent;

    var substateInstance:FlxSubState = nextSubState.createInstance();
    if (previousTopSubState == substateInstance)
    {
      if (onPrepareError != null) onPrepareError('The requested substate is already active.');
      return;
    }

    prepareSubState(substateInstance, asyncPreparation, () ->
    {
      if (FlxG.state != rootState)
      {
        substateInstance.destroy();
        if (onPrepareError != null) onPrepareError('The root state changed while preparing the requested substate.');
        return;
      }
      if (previousTopSubState != null)
      {
        if (getTopmostSubState(rootState, false) != previousTopSubState)
        {
          substateInstance.destroy();
          if (onPrepareError != null) onPrepareError('The active substate changed while preparing the requested substate.');
          return;
        }
        @:privateAccess
        if (previousTopSubState._parentState != parentState)
        {
          substateInstance.destroy();
          if (onPrepareError != null) onPrepareError('The parent state changed while preparing the requested substate.');
          return;
        }
      }
      else if (getTopmostSubState(rootState, false) != null)
      {
        substateInstance.destroy();
        if (onPrepareError != null) onPrepareError('A substate became active while preparing the requested substate.');
        return;
      }

      // :sob:
      if (Std.isOfType(parentState, MusicBeatState))
      {
        cast(parentState, MusicBeatState).replaceSubStateForTransition(substateInstance);
      }
      else if (Std.isOfType(parentState, MusicBeatSubState))
      {
        cast(parentState, MusicBeatSubState).replaceSubStateForTransition(substateInstance);
      }
      else
      {
        parentState.openSubState(substateInstance);
      }
    }, onPrepared, onPrepareError);
  }
}
