package utils;

import haxe.CallStack;

class CrashReport
{
	static var recentLog:Array<String> = [];
	inline static var LOG_LINES:Int = 40;
	static var logHooked:Bool = false;
	#if target.threaded
	static var logLock:sys.thread.Mutex = new sys.thread.Mutex();
	#end
	static var startStamp:Float = haxe.Timer.stamp();

	static var skippedSettings:Array<String> = ["arrowRGB", "arrowRGBPixel"];

	public static function hookTrace():Void
	{
		if(logHooked) return;
		logHooked = true;
		var original = haxe.Log.trace;
		haxe.Log.trace = function(v:Dynamic, ?infos:haxe.PosInfos) {
			try {
				var line:String = Std.string(v);
				if (line.length > 300) line = line.substr(0, 300) + '...';
				if (infos != null) line = infos.fileName + ':' + infos.lineNumber + ': ' + line;
				#if target.threaded logLock.acquire(); #end
				recentLog.push(line);
				if(recentLog.length > LOG_LINES) recentLog.shift();
				#if target.threaded logLock.release(); #end
			} catch (_:Dynamic) {}
			original(v, infos);
		};
	}

	public static function stackText(stack:Array<StackItem>):String
	{
		var lines:Array<String> = [];
		if(stack != null)
			for (item in stack)
				lines.push(stackItemText(item));
		return lines.join('\n');
	}

	static function stackItemText(item:StackItem):String
	{
		return switch (item)
		{
			case CFunction: 'Non-Haxe (C) Function';
			case Module(c): 'Module $c';
			case FilePos(parent, file, line, _):
				switch (parent)
				{
					case Method(_, func): '${file.replace('.hx', '')}.$func() [line $line]';
					case _: '${file.replace('.hx', '')} [line $line]';
				}
			case LocalFunction(v): 'Local Function $v';
			case Method(cl, m): '$cl - $m';
		}
	}

	public static function build(what:String, ?error:String, ?stack:String, ?cause:String):String
	{
		var out:StringBuf = new StringBuf();
		inline function heading(title:String) out.add('\n===== $title =====\n');

		section(out, () -> {
			out.add('${safeTitle()} crash report\n');
			out.add('What happened: $what\n');
			out.add('Time: ${Date.now().toString()}\n');
			out.add('Game running for: ${formatSeconds(haxe.Timer.stamp() - startStamp)}\n');
			out.add('System: ${Sys.systemName()}');
			#if lime
			try out.add(' (${lime.system.System.platformLabel})') catch(_:Dynamic) {}
			#end
			out.add('\n');
		});

		if(error != null)
		{
			heading('Error');
			out.add(error + '\n');
			if(cause != null && cause.length > 0) out.add('Likely cause: $cause\n');
			if (stack != null && stack.length > 0)
			{
				out.add('\nCall stack (newest first):\n');
				out.add(stack + '\n');
			}
			if(error.contains('hxSehException') || error.contains('EXCEPTION_'))
			{
				out.add('\nThis was a native crash (memory access or similar) that the game turned into an error. '
					+ 'The call stack above is where it happened.\n');
				var fault:String = NativeFault.text();
				if(fault != null) out.add('Native error: $fault\n');
			}
		}

		heading('Where');
		section(out, () -> addWhere(out));

		heading('Scripts');
		section(out, () -> addScripts(out));

		heading('Frame');
		section(out, () -> {
			if (Main.fpsVar != null) out.add('FPS counter: ${Math.round(Main.fpsVar.currentFPS)}\n');
		});

		heading('Memory');
		section(out, () -> {
			out.add('RAM used: ${mb(debug.FPSCounter.currentRAM())}   Peak: ${mb(debug.FPSCounter.peakRAM())}\n');
			#if cpp
			out.add('Haxe GC: ${mb(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE))} in use, '
				+ '${mb(cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_RESERVED))} reserved\n');
			#end
		});

		heading('Settings');
		section(out, () -> addSettings(out));

		heading('Last log lines (oldest first)');
		section(out, () -> {
			#if target.threaded logLock.acquire(); #end
			var lines:Array<String> = recentLog.copy();
			#if target.threaded logLock.release(); #end
			if (lines.length == 0) out.add('(nothing was traced)\n');
			for(line in lines) out.add(line + '\n');
		});

		return out.toString();
	}

	static function section(out:StringBuf, fill:Void->Void):Void
	{
		try fill()
		catch (e:Dynamic)
			out.add('(could not read this part: $e)\n');
	}

	static function addWhere(out:StringBuf):Void
	{
		var state = FlxG.state;
		out.add('Screen: ${state == null ? 'none' : Type.getClassName(Type.getClass(state))}');
		if(state != null && state.subState != null) out.add(' (open: ${Type.getClassName(Type.getClass(state.subState))})');
		out.add('\n');

		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			out.add('Mod folder: ${Mods.currentModDirectory}\n');

		var song = PlayState.SONG;
		if (song != null)
		{
			out.add('Song: ${song.song}   Difficulty: ${safe(() -> Difficulty.getString())}\n');
			out.add('BPM: ${song.bpm}   Speed: ${song.speed}   Stage: ${song.stage}\n');
			out.add('Characters: ${song.player1} / ${song.player2} / ${song.gfVersion}\n');
		}
		else out.add('No song loaded.\n');
		out.add('Story mode: ${PlayState.isStoryMode}   From chart editor: ${PlayState.chartingMode}\n');

		var game:PlayState = Std.isOfType(state, PlayState) ? cast state : null;
		if(game != null)
		{
			@:privateAccess {
				out.add('Song position: ${formatSeconds(Conductor.songPosition / 1000)} of ${formatSeconds(game.songLength / 1000)}'
					+ '   Step: ${game.curStep}   Beat: ${game.curBeat}\n');
				out.add('Notes waiting: ${game.unspawnNotes != null ? game.unspawnNotes.length : 0}   '
					+ 'Notes on screen: ${game.notes != null ? game.notes.length : 0}\n');
				out.add('Score: ${game.songScore}   Misses: ${game.songMisses}   Health: ${game.health}\n');
			}
		}
	}

	static function addScripts(out:StringBuf):Void
	{
		var game:PlayState = Std.isOfType(FlxG.state, PlayState) ? cast FlxG.state : null;
		if(game == null)
		{
			out.add('Not in a song, so no song scripts are running.\n');
			return;
		}
		var count:Int = 0;
		#if LUA_ALLOWED
		for (script in game.luaArray.copy())
		{
			if(script == null) continue;
			out.add('Lua: ${script.scriptName}' + (script.closed ? ' (closed)' : '') + '\n');
			count++;
		}
		#end
		#if HSCRIPT_ALLOWED
		for (script in game.hscriptArray.copy())
		{
			if(script == null) continue;
			out.add('HScript: ${script.origin}\n');
			count++;
		}
		#end
		if (count == 0) out.add('No scripts loaded.\n');
	}

	static function addSettings(out:StringBuf):Void
	{
		var fields:Array<String> = Reflect.fields(ClientPrefs.data);
		fields.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		for(field in fields)
		{
			if (skippedSettings.contains(field)) continue;
			var value:Dynamic = Reflect.field(ClientPrefs.data, field);
			if (Reflect.isFunction(value)) continue;
			var text:String = Std.string(value);
			if(text.length > 200) text = text.substr(0, 200) + '...';
			out.add('$field = $text\n');
		}
	}

	static function safe(f:Void->String):String
	{
		try return f()
		catch (_:Dynamic) return '?';
	}

	static function safeTitle():String
	{
		return 'Threadripper Engine v' + states.MainMenuState.threadripperVersion;
	}

	static function mb(bytes:Float):String
		return '${Math.round(bytes / 1048576)} MB';

	static function formatSeconds(s:Float):String
	{
		if(Math.isNaN(s) || s < 0) s = 0;
		var total:Int = Std.int(s);
		var h:Int = Std.int(total / 3600);
		var m:Int = Std.int((total % 3600) / 60);
		var sec:Int = total % 60;
		return (h > 0 ? '${h}h ' : '') + '${m}m ${sec}s';
	}
}
