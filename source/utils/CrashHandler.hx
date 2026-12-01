package utils;

import flixel.FlxState;
import haxe.CallStack;
import haxe.io.Path;
import openfl.Lib;
import openfl.errors.Error;
import openfl.events.ErrorEvent;
import openfl.events.UncaughtErrorEvent;

// crash handler by yoshicrafter29 and majigsaw77
class CrashHandler
{
	public static var errorMessage:String = "";

	static var __superCoolErrorMessagesArray:Array<String> = [
		"A fatal error has occ- wait what?",
		"missigno.",
		"oopsie daisies!! you did a fucky wucky!!",
		"i think you fogot a semicolon",
		"null balls reference",
		"get friday night funkd'",
		"engine skipped a heartbeat",
		"Impossible...",
		"Patience is key for success... Don't give up.",
		"It's no longer in its early stages... is it?",
		"It took me half a day to code that in",
		"You should make an issue... NOW!!",
		"> Crash Handler written by: yoshicrafter29",
		"broken ch-... wait what are we talking about",
		"could not access variable you.dad",
		"What have you done...",
		"THERE ARENT COUGARS IN SCRIPTING!!! I HEARD IT!!",
		"no, thats not from system.windows.forms",
		"you better link a screenshot if you make an issue, or at least the crash.txt",
		"stack trace more like dunno i dont have any jokes",
		"oh the misery. everybody wants to be my enemy",
		"have you heard of soulles dx",
		"i thought it was invincible",
		"did you deleted coconut.png",
		"have you heard of missing json's cousin null function reference",
		"sad that linux users wont see this banger of a crash handler",
		"woopsie",
		"oopsie",
		"woops",
		"silly me",
		"my bad",
		"first time, huh?",
		"did somebody say yoga",
		"we forget a thousand things everyday... make sure this is one of them.",
		"SAY GOODBYE TO YOUR KNEECAPS, CHUCKLEHEAD",
		"motherfucking ordinal 344 (TaskDialog) forcing me to create a even fancier window",
		"Died due to missing a sawblade. (Press Space to dodge!)",
		"yes rico, kaboom.",
		"hey, while in freeplay, press shift while pressing space",
		"goofy ahh engine",
		"pssst, try typing debug7 in the options menu",
		"this crash handler is sponsored by rai-",
		"",
		"did you know a jiffy is an actual measurement of time",
		"how many hurt notes did you put",
		"FPS: 0",
		"\r\ni am a secret message",
		"this is garnet",
		"Error: Sorry i already have a girlfriend",
		"did you know theres a total of 51 silly messages",
		"whoopsies looks like i forgot to fix this",
		"Game used Crash. It's super effective!",
		"What in the fucking shit fuck dick!",
		"The engine got constipated. Sad.",
		"shit.",
		"NULL",
		"Five big booms. BOOM, BOOM, BOOM, BOOM, BOOM!!!!!!!!!!",
		"uhhhhhhhhhhhhhhhh... i dont think this is normal...",
		"lobotomy moment",
		"ARK: Survival Evolved",
		"my names Threadripper Engine, and I'm an crashaholic",
		"JS, more like buggy engine lol"
	];

	static var commonCrashers:Map<String, String> = [
		'Paths.addAnimAndCheck()' => "You're missing a config file for your note splash skin.",
		'JsonParser.invalidChar()' => "Your json is either formatted incorrectly or corrupted."
	];

	public static var extraLines:Array<String> = ['\n\n'];

	public static var lastReportPath:String = null;

	static inline var FOLDER:String = "crash/";
	static inline var RUNNING_FILE:String = "crash/running-snapshot.txt";
	static inline var SNAPSHOT_SECONDS:Float = 10;

	static var snapshotTimer:Float = 0;
	static var handlingCrash:Bool = false;

	public static function init():Void
	{
		CrashReport.hookTrace();
		NativeFault.install();
		Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtError);
		untyped __global__.__hxcpp_set_critical_error_handler(onError);
		checkLastRun();
	}

	public static function startWatching():Void
	{
		writeSnapshot();
		FlxG.signals.postStateSwitch.add(writeSnapshot);
		FlxG.signals.postUpdate.add(function() {
			if (!Std.isOfType(FlxG.state, PlayState)) return;
			snapshotTimer += FlxG.elapsed;
			if (snapshotTimer >= SNAPSHOT_SECONDS) writeSnapshot();
		});
		lime.app.Application.current.onExit.add(_ -> cleanExit());
	}

	public static function cleanExit():Void
	{
		try {
			if(FileSystem.exists(RUNNING_FILE)) FileSystem.deleteFile(RUNNING_FILE);
		} catch (_:Dynamic) {}
	}

	static function writeSnapshot():Void
	{
		snapshotTimer = 0;
		try {
			makeFolder();
			File.saveContent(RUNNING_FILE, CrashReport.build('The game closed without warning (no error could be caught). '
				+ 'This is what it was doing up to ${Std.int(SNAPSHOT_SECONDS)} seconds before. '
				+ 'If you closed it with Task Manager or the PC lost power, ignore this.'));
		} catch (_:Dynamic) {}
	}

	static function checkLastRun():Void
	{
		try {
			if (!FileSystem.exists(RUNNING_FILE)) return;
			var path:String = reportPath('closed-without-warning');
			File.saveContent(path, File.getContent(RUNNING_FILE));
			FileSystem.deleteFile(RUNNING_FILE);
			Sys.println('The last run closed without warning. Its last snapshot is saved in ' + Path.normalize(path));
		} catch (_:Dynamic) {}
	}

	static function makeFolder():Void
		if(!FileSystem.exists(FOLDER)) FileSystem.createDirectory(FOLDER);

	static function reportPath(?suffix:String):String
	{
		var dateNow:String = Date.now().toString().replace(" ", "_").replace(":", "'");
		var base:String = FOLDER + "ThreadripperEngine_" + dateNow + (suffix != null ? '_$suffix' : '');
		var path:String = base + ".log";
		var n:Int = 2;
		while (FileSystem.exists(path)) path = base + '_${n++}.log';
		return path;
	}

	public static function saveReport(what:String, error:String, ?stack:String, ?cause:String):String
	{
		try {
			makeFolder();
			var path:String = reportPath();
			File.saveContent(path, CrashReport.build(what, error, stack, cause));
			Sys.println('Crash report saved in ' + Path.normalize(path));
			return path;
		} catch(e:Dynamic) {
			trace('Couldn\'t save the crash report. ($e)');
			return null;
		}
	}

	public static function reportCaught(what:String, error:Dynamic):Void
		saveReport(what + ' (the game kept running)', Std.string(error), CrashReport.stackText(CallStack.exceptionStack()));

	private static function onUncaughtError(e:UncaughtErrorEvent):Void
	{
		try
		{
			e.preventDefault();
			e.stopPropagation();
			e.stopImmediatePropagation();
		}
		catch (_:Dynamic) {}

		if(handlingCrash && Std.isOfType(FlxG.state, Crash))
		{
			Sys.println('The crash screen crashed too: ${Std.string(e.error)}');
			return;
		}
		handlingCrash = true;

		try
		{
			errorMessage = "";

			var m:String = Std.string(e.error);
			if(Std.isOfType(e.error, Error))
			{
				var err = cast(e.error, Error);
				m = '${err.message}';
			}
			else if(Std.isOfType(e.error, ErrorEvent))
			{
				var err = cast(e.error, ErrorEvent);
				m = '${err.text}';
			}
			var stackLabel:String = CrashReport.stackText(CallStack.exceptionStack()).replace('\n', '\r\n');

			var crashReason = '';
			for(source => reason in commonCrashers) {
				if (stackLabel.contains(source)) {
					crashReason = reason;
					if (!extraLines.contains(crashReason)) extraLines.push(crashReason);
				}
			}

			lastReportPath = saveReport('Uncaught error', m, stackLabel.replace('\r\n', '\n'), crashReason);
			cleanExit();

			for(line in extraLines)
				stackLabel += line;
			errorMessage += 'Uncaught Error: $m\n\n$stackLabel';
			Sys.println(errorMessage);
		}
		catch (e:Dynamic)
			trace(e);

		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = false;

		FlxG.switchState(() -> new Crash());
	}

	private static function onError(message:Dynamic):Void
		throw Std.string(message);
}

@:access(utils.CrashHandler)
class Crash extends MusicBeatState
{
	override public function create()
	{
		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF232323;
		add(bg);

		var ohNo:FlxText = new FlxText(0, 0, 1280, 'Threadripper Engine has crashed!');
		ohNo.setFormat(Paths.font('jetbrains.ttf'), 48, FlxColor.WHITE, FlxTextAlign.CENTER);
		ohNo.alpha = 0;
		ohNo.screenCenter();
		ohNo.y = 14;
		add(ohNo);

		var ohNo2:FlxText = new FlxText(0, 0, 1280, CrashHandler.__superCoolErrorMessagesArray[FlxG.random.int(0, CrashHandler.__superCoolErrorMessagesArray.length - 1)]);
		ohNo2.setFormat(Paths.font('jetbrains.ttf'), 18, FlxColor.WHITE, FlxTextAlign.CENTER);
		ohNo2.alpha = 0;
		ohNo2.screenCenter();
		ohNo2.y = 64;
		add(ohNo2);

		var ohNo3:FlxText = new FlxText(0, 0, 1280, "Crash Handler by YoshiCrafter29 and MAJigsaw77\nCrash UI State by Nael2xd");
		ohNo3.setFormat(Paths.font('jetbrains.ttf'), 18, FlxColor.WHITE);
		ohNo3.alpha = 0;
		ohNo3.screenCenter();
		ohNo3.y = 580;
		ohNo3.x = 30;
		add(ohNo3);

		var ohNo4:FlxText = new FlxText(0, 0, 1280,
			CrashHandler.lastReportPath != null
				? 'A full crash report (song, settings, scripts, RAM) was saved to\n' + CrashHandler.lastReportPath + '. Send that file to report this bug.'
				: "The crash report couldn't be saved. Press [F2] to screenshot this error.");
		ohNo4.setFormat(Paths.font('jetbrains.ttf'), 22, FlxColor.WHITE, FlxTextAlign.CENTER);
		ohNo4.alpha = 0;
		ohNo4.screenCenter();
		ohNo4.y = 620;
		add(ohNo4);

		var stripClub:Array<String> = CrashHandler.errorMessage.split("\n");
		if(stripClub.length > 22)
			stripClub = stripClub.slice(0, 21).concat(['... (${stripClub.length - 21} more lines in the crash report)']);
		var i:Int = -1;
		var crash:Array<FlxText> = [];

		for (line in stripClub)
		{
			i++;
			crash.push(new FlxText(180, 0, 1280, line));
			crash[i].setFormat(Paths.font('jetbrains.ttf'), 20, FlxColor.WHITE, FlxTextAlign.LEFT);
			crash[i].alpha = 0;
			crash[i].screenCenter();
			crash[i].x = 70;
			crash[i].y = 110 + (20 * i);
			add(crash[i]);
		}

		var tip:FlxText = new FlxText(180, 0, 1280, "Press any key to restart." + (CrashHandler.lastReportPath != null ? " (ENTER opens the crash folder)" : ""));
		tip.setFormat(Paths.font('jetbrains.ttf'), 36, FlxColor.WHITE, FlxTextAlign.CENTER);
		tip.alpha = 0;
		tip.screenCenter();
		tip.y = 670;
		add(tip);

		FlxTween.tween(ohNo, {alpha: 1}, 0.5);
		FlxTween.tween(ohNo2, {alpha: 1}, 0.5);
		FlxTween.tween(ohNo3, {alpha: 0.25}, 0.5);
		FlxTween.tween(ohNo4, {alpha: 1}, 0.5);
		FlxTween.tween(tip, {alpha: 1}, 0.5);
		for(spr in crash)
			FlxTween.tween(spr, {alpha: 1}, 0.5);

		FlxG.sound.play(Paths.sound('cancelMenu'));

		super.create();
	}

	var clicked:Bool = false;

	override public function update(elapsed:Float)
		if (FlxG.keys.justPressed.ANY && !clicked)
		{
			FlxTransitionableState.skipNextTransIn = false;
			if(FlxG.keys.justPressed.ENTER && CrashHandler.lastReportPath != null)
			{
				openCrashFolder();
			}
			else if(!FlxG.keys.justPressed.F2) {
				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxG.switchState(() -> new states.MainMenuState());
			}
		}

	static function openCrashFolder():Void
	{
		try {
			#if windows
			Sys.command('explorer', ['/select,', haxe.io.Path.normalize(FileSystem.fullPath(CrashHandler.lastReportPath)).replace('/', '\\')]);
			#elseif mac
			Sys.command('open', ['-R', FileSystem.fullPath(CrashHandler.lastReportPath)]);
			#elseif linux
			Sys.command('xdg-open', [FileSystem.fullPath(CrashHandler.FOLDER)]);
			#end
		} catch (e:Dynamic) trace('Couldn\'t open the crash folder: $e');
	}
}
