package backend;

import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import haxe.Json;

typedef WeekFile =
{
	// JSON variables
	var songs:Array<Dynamic>;
	var weekCharacters:Array<String>;
	var weekBackground:String;
	var weekBefore:String;
	var storyName:String;
	var weekName:String;
	var startUnlocked:Bool;
	var hiddenUntilUnlocked:Bool;
	var hideStoryMode:Bool;
	var hideFreeplay:Bool;
	var difficulties:String;
}

class WeekData {
	public static var weeksLoaded:Map<String, WeekData> = new Map<String, WeekData>();
	public static var weeksList:Array<String> = [];
	public var folder:String = '';

	// JSON variables
	public var songs:Array<Dynamic>;
	public var weekCharacters:Array<String>;
	public var weekBackground:String;
	public var weekBefore:String;
	public var storyName:String;
	public var weekName:String;
	public var startUnlocked:Bool;
	public var hiddenUntilUnlocked:Bool;
	public var hideStoryMode:Bool;
	public var hideFreeplay:Bool;
	public var difficulties:String;

	public var fileName:String;

	public static function createWeekFile():WeekFile {
		var weekFile:WeekFile = {
			songs: [["Bopeebo", "face", [146, 113, 253]], ["Fresh", "face", [146, 113, 253]], ["Dad Battle", "face", [146, 113, 253]]],
			#if BASE_GAME_FILES
			weekCharacters: ['dad', 'bf', 'gf'],
			#else
			weekCharacters: ['bf', 'bf', 'gf'],
			#end
			weekBackground: 'stage',
			weekBefore: 'tutorial',
			storyName: 'Your New Week',
			weekName: 'Custom Week',
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: false,
			hideFreeplay: false,
			difficulties: ''
		};
		return weekFile;
	}

	// HELP: Is there any way to convert a WeekFile to WeekData without having to put all variables there manually? I'm kind of a noob in haxe lmao
	public function new(weekFile:WeekFile, fileName:String) {
		// here ya go - MiguelItsOut
		for (field in Reflect.fields(weekFile))
			if(Reflect.fields(this).contains(field)) // Reflect.hasField() won't fucking work :/
				Reflect.setProperty(this, field, Reflect.getProperty(weekFile, field));

		this.fileName = fileName;
	}

	public static function reloadWeekFiles(isStoryMode:Null<Bool> = false)
	{
		weeksList = [];
		weeksLoaded.clear();
		#if MODS_ALLOWED
		var directories:Array<String> = [Paths.mods(), Paths.getSharedPath()];
		var originalLength:Int = directories.length;

		for (mod in Mods.parseList().enabled)
			directories.push(Paths.mods(mod + '/'));
		#else
		var directories:Array<String> = [Paths.getSharedPath()];
		var originalLength:Int = directories.length;
		#end

		var sexList:Array<String> = CoolUtil.coolTextFile(Paths.getSharedPath('weeks/weekList.txt'));
		for (i in 0...sexList.length) {
			for (j in 0...directories.length) {
				var fileToCheck:String = directories[j] + 'weeks/' + sexList[i] + '.json';
				if(!weeksLoaded.exists(sexList[i])) {
					var week:WeekFile = getWeekFile(fileToCheck);
					if(week != null) {
						var weekFile:WeekData = new WeekData(week, sexList[i]);

						#if MODS_ALLOWED
						if(j >= originalLength) {
							weekFile.folder = directories[j].substring(Paths.mods().length, directories[j].length-1);
						}
						#end

						if(weekFile != null && (isStoryMode == null || (isStoryMode && !weekFile.hideStoryMode) || (!isStoryMode && !weekFile.hideFreeplay))) {
							weeksLoaded.set(sexList[i], weekFile);
							weeksList.push(sexList[i]);
						}
					}
				}
			}
		}

		#if MODS_ALLOWED
		for (i in 0...directories.length) {
			var directory:String = directories[i] + 'weeks/';
			if(FileSystem.exists(directory)) {
				var listOfWeeks:Array<String> = CoolUtil.coolTextFile(directory + 'weekList.txt');
				for (daWeek in listOfWeeks)
				{
					var path:String = directory + daWeek + '.json';
					if(FileSystem.exists(path))
					{
						addWeek(daWeek, path, directories[i], i, originalLength);
					}
				}

				for (file in FileSystem.readDirectory(directory))
				{
					var path = haxe.io.Path.join([directory, file]);
					if (!FileSystem.isDirectory(path) && file.endsWith('.json'))
					{
						addWeek(file.substr(0, file.length - 5), path, directories[i], i, originalLength);
					}
				}
			}
		}
		#end
	}

	private static function addWeek(weekToCheck:String, path:String, directory:String, i:Int, originalLength:Int)
	{
		if(!weeksLoaded.exists(weekToCheck))
		{
			var week:WeekFile = getWeekFile(path);
			if(week != null)
			{
				var weekFile:WeekData = new WeekData(week, weekToCheck);
				if(i >= originalLength)
				{
					#if MODS_ALLOWED
					weekFile.folder = directory.substring(Paths.mods().length, directory.length-1);
					#end
				}
				if((PlayState.isStoryMode && !weekFile.hideStoryMode) || (!PlayState.isStoryMode && !weekFile.hideFreeplay))
				{
					weeksLoaded.set(weekToCheck, weekFile);
					weeksList.push(weekToCheck);
				}
			}
		}
	}

	private static function getWeekFile(path:String):WeekFile {
		var rawJson:String = null;
		#if MODS_ALLOWED
		if(FileSystem.exists(path)) {
			rawJson = File.getContent(path);
		}
		#else
		if(OpenFlAssets.exists(path)) {
			rawJson = Assets.getText(path);
		}
		#end

		if(rawJson != null && rawJson.length > 0) {
			return cast tjson.TJSON.parse(rawJson);
		}
		return null;
	}

	public static inline var ALL_SONGS:String = '__allsongs__';

	// songs no week claims get a secret week, nobody gets left out
	public static function addAllSongWeeks()
	{
		#if sys
		var all:Bool = ClientPrefs.data.showAllSongs;
		var fromMod:Bool = ClientPrefs.data.showAllSongsFromMod;
		if(!all && !fromMod) return;

		var listed:Map<String, Bool> = [];
		for(name in weeksList)
		{
			var week:WeekData = weeksLoaded.get(name);
			if(week == null || week.songs == null) continue;
			for(song in week.songs)
				if(song != null && song[0] != null) listed.set(Paths.formatToSongPath(Std.string(song[0])), true);
		}

		var sources:Array<Array<String>> = [];
		if(all) {
			sources.push([Paths.getSharedPath('data/'), '']);
			sources.push(['assets/data/', '']);
		}
		#if MODS_ALLOWED
		var mods = Mods.parseList();
		if(all)
		{
			sources.push([Paths.mods('data/'), '']);
			for(mod in (fromMod ? mods.all : mods.enabled)) sources.push([Paths.mods(mod + '/data/'), mod]);
		}
		else if(mods.enabled.length > 0) sources.push([Paths.mods(mods.enabled[0] + '/data/'), mods.enabled[0]]);
		else sources.push([Paths.mods('data/'), '']);
		#end

		var icons:Map<String, Array<Dynamic>> = [];
		for (src in sources)
		{
			var dir:String = src[0];
			try {
				if(!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) continue;
				var folders:Array<String> = [for (f in FileSystem.readDirectory(dir)) if(FileSystem.isDirectory(dir + f)) f];
				folders.sort((a, b) -> Reflect.compare(a.toLowerCase(), b.toLowerCase()));

				for(folder in folders)
				{
					var key:String = Paths.formatToSongPath(folder);
					if(listed.exists(key)) continue;
					var charts:Array<String> = chartsIn(dir + folder + '/');
					var diffs:String = diffsFrom(key, charts);
					if(diffs.length < 1) continue;
					listed.set(key, true);

					var opp:Array<Dynamic> = oppIcon(dir + folder + '/', key, charts, src[1], icons);
					var file:WeekFile = createWeekFile();
					file.songs = [([folder, opp[0], opp[1]] : Array<Dynamic>)];
					file.weekBefore = '';
					file.storyName = folder;
					file.weekName = folder;
					file.hideStoryMode = true;
					file.difficulties = diffs;

					var name:String = ALL_SONGS + src[1] + '/' + key;
					var week:WeekData = new WeekData(file, name);
					week.folder = src[1];
					weeksLoaded.set(name, week);
					weeksList.push(name);
				}
			}
			catch(e:Dynamic) trace('show all songs: could not read "$dir" ($e)');
		}
		#end
	}

	#if sys
	static function chartsIn(dir:String):Array<String>
	{
		var files:Array<String> = [];
		for(f in FileSystem.readDirectory(dir))
		{
			var lower:String = f.toLowerCase();
			var ext:Int = lower.lastIndexOf('.');
			if(ext < 0) continue;
			var base:String = lower.substr(0, ext);
			switch(lower.substr(ext))
			{
				case '.json', '.thr', '.tbl':
					if(base == 'events' || base.startsWith('events-') || base.startsWith('dialogue') || base.endsWith('-metadata')) continue;
					if(!FileSystem.isDirectory(dir + f)) files.push(f);
			}
		}
		return files;
	}

	static inline function baseOf(file:String):String
		return file.substr(0, file.lastIndexOf('.')).toLowerCase();

	static function diffsFrom(song:String, charts:Array<String>):String
	{
		var found:Array<String> = [];
		for(c in charts)
		{
			var base:String = baseOf(c);
			var diff:String = null;
			if(base == song) diff = Difficulty.getDefault();
			else if(base.startsWith(song + '-') && base.length > song.length + 1)
			{
				var raw:String = base.substr(song.length + 1);
				diff = raw.charAt(0).toUpperCase() + raw.substr(1);
			}
			if(diff != null && !found.contains(diff)) found.push(diff);
		}
		// chart names are all over the place so every file is a difficulty, fuck it
		if(found.length < 1)
			for (c in charts)
			{
				var base:String = baseOf(c);
				var diff:String = base.charAt(0).toUpperCase() + base.substr(1);
				if(!found.contains(diff)) found.push(diff);
			}
		var sorted:Array<String> = [for(d in Difficulty.defaultList) if(found.contains(d)) d];
		for (d in found) if(!sorted.contains(d)) sorted.push(d);
		return sorted.join(',');
	}

	static var p2Reg:EReg = ~/"player2"\s*:\s*"([^"]*)"/;

	static function oppIcon(dir:String, song:String, charts:Array<String>, mod:String, cache:Map<String, Array<Dynamic>>):Array<Dynamic>
	{
		var fallback:Array<Dynamic> = ['face', [146, 113, 253]];
		try {
			var chart:String = charts[0];
			for (c in charts) if(baseOf(c) == song) chart = c;

			var p2:String = null;
			if(chart.toLowerCase().endsWith('.json'))
			{
				// these charts are fat as hell, just peek at the start
				var inp = File.read(dir + chart, true);
				try {
					var head:String = inp.read(Std.int(Math.min(FileSystem.stat(dir + chart).size, 65536))).toString();
					if(p2Reg.match(head)) p2 = p2Reg.matched(1);
				} catch(e:Dynamic) {}
				inp.close();
			}
			else p2 = notefield.chart.ThrChart.player2Of(dir + chart);
			if(p2 == null || p2.length < 1) return fallback;

			var id:String = mod + '/' + p2;
			if(!cache.exists(id)) {
				var got:Array<Dynamic> = charIcon(p2, mod);
				cache.set(id, got != null ? got : fallback);
			}
			return cache.get(id);
		}
		catch(e:Dynamic) {}
		return fallback;
	}

	static function charIcon(name:String, mod:String):Array<Dynamic>
	{
		var key:String = 'characters/$name.json';
		var paths:Array<String> = [];
		#if MODS_ALLOWED
		if(mod != null && mod.length > 0) paths.push(Paths.mods('$mod/$key'));
		for (g in Mods.getGlobalMods()) paths.push(Paths.mods('$g/$key'));
		paths.push(Paths.mods(key));
		#end
		paths.push(Paths.getSharedPath(key));

		for (path in paths)
		{
			if(!FileSystem.exists(path)) continue;
			var json:Dynamic = tjson.TJSON.parse(File.getContent(path));
			var icon:String = json.healthicon;
			if(icon == null || icon.length < 1) icon = name;
			var bar:Array<Int> = json.healthbar_colors;
			var col:Array<Int> = (bar != null && bar.length > 2) ? [bar[0], bar[1], bar[2]] : [146, 113, 253];
			return ([icon, col] : Array<Dynamic>);
		}
		return null;
	}
	#end

	//   FUNCTIONS YOU WILL PROBABLY NEVER NEED TO USE

	//To use on PlayState.hx or Highscore stuff
	public static function getWeekFileName():String {
		return weeksList[PlayState.storyWeek];
	}

	//Used on LoadingState, nothing really too relevant
	public static function getCurrentWeek():WeekData {
		return weeksLoaded.get(weeksList[PlayState.storyWeek]);
	}

	public static function setDirectoryFromWeek(?data:WeekData = null) {
		Mods.currentModDirectory = '';
		if(data != null && data.folder != null && data.folder.length > 0) {
			Mods.currentModDirectory = data.folder;
		}
	}
}
