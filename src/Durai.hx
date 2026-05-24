package;

import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
import haxe.ds.StringMap; // Using StringMap for efficient string key-value storage
import haxe.Json;

using StringTools;

/**
	A command-line utility to scan source code files for specific keywords in comments.
	Currently looks for "TODO" and "FIXME".
	The output is grouped by keyword, showing the relative file path, line number,
	and the text following the keyword.
**/
class Durai {
	/**
		The list of keywords to search for within comments.
		This can be extended in the future to include more terms.
	**/
	public static var keywords:Array<String> = ["TODO", "FIXME", "NOTE", "BUG"];

	/**
		The list of file extensions to scan.
	**/
	public static var validExtensions:Array<String> = [
		"rb", "py", "cpp", "c", "h", "hpp", "cc", "cxx", "go", "rs", "js", "ts", "jsx", "tsx", "hx"
	];

	/**
		The path to the local configuration file used to store custom keywords.
	**/
	public static var configPath:String = ".durai.json";

	/**
		A map to store the results, grouped by keyword.
		Each keyword maps to an array of formatted strings (e.g., "file.hx:line text").
	**/
	public static var results:StringMap<Array<{description:String, location:String}>>;

	/**
		The main entry point for the utility. Parses command line arguments and routes
		to the appropriate subcommand (run, add, remove, list).
	**/
	public static function run() {
		var args = Sys.args();
		var command = args.length > 0 ? args[0] : "run";

		switch (command) {
			case "add":
				if (args.length < 2) {
					Sys.println("Usage: durai add <keyword>");
					return;
				}
				var newKeyword = args[1].toUpperCase();
				loadKeywords();
				if (keywords.indexOf(newKeyword) == -1) {
					keywords.push(newKeyword);
					saveKeywords();
					Sys.println('Added keyword: $newKeyword');
				} else {
					Sys.println('Keyword "$newKeyword" already exists.');
				}
			case "remove":
				if (args.length < 2) {
					Sys.println("Usage: durai remove <keyword>");
					return;
				}
				var target = args[1].toUpperCase();
				loadKeywords();
				if (keywords.remove(target)) {
					saveKeywords();
					Sys.println('Removed keyword: $target');
				} else {
					Sys.println('Keyword "$target" not found.');
				}
			case "list":
				loadKeywords();
				Sys.println("Current keywords:");
				for (k in keywords) {
					Sys.println(' - $k');
				}
			case "run":
				executeScan(false);
			// case "html":
			// 	buildWebUI();
			case "help":
				printHelp();
			default:
				if (command == "-h" || command == "--help") {
					printHelp();
				} else {
					Sys.println('Unknown command: $command');
					Sys.println("Run 'durai help' for a list of available commands.");
				}
		}
	}

	/**
		Prints the help information, including commands and the build number.
	**/
	public static function printHelp() {
		Sys.println("Durai CLI Tool - Build Number: " + BuildMacro.getBuildNumber());
		Sys.println("");
		Sys.println("Usage: durai <command> [options]");
		Sys.println("");
		Sys.println("Commands:");
		Sys.println("  run              Scan the codebase for keywords in comments (default command)");
		Sys.println("  add <keyword>    Add a new keyword to track (e.g., durai add BUG)");
		Sys.println("  remove <keyword> Remove a tracked keyword");
		Sys.println("  list             List all currently tracked keywords");
		Sys.println("  html             Build and generate the web UI");
		Sys.println("  help             Show this help message");
		Sys.println("");
	}

	/**
		Loads keywords from the configuration file if it exists.
	**/
	public static function loadKeywords() {
		if (FileSystem.exists(configPath)) {
			try {
				var content = File.getContent(configPath);
				var config = Json.parse(content);
				if (config.keywords != null && Std.isOfType(config.keywords, Array)) {
					var arr:Array<Dynamic> = cast config.keywords;
					keywords = [for (item in arr) Std.string(item)];
				}
			} catch (e:Dynamic) {
				Sys.println('Warning: Could not parse $configPath. Using default keywords.');
			}
		}
	}

	/**
		Saves the current list of keywords to the configuration file.
	**/
	public static function saveKeywords() {
		var config = {keywords: keywords};
		File.saveContent(configPath, Json.stringify(config, null, "\t"));
	}

	/**
		Initializes the result storage, starts scanning from the current directory,
		and then outputs the collected findings.
	**/
	public static function executeScan(asHtml:Bool = false) {
		loadKeywords();
		results = new StringMap<Array<{description:String, location:String}>>();
		for (keyword in keywords) {
			results.set(keyword, []);
		}

		var startPath = "."; // Start scanning from the current directory
		findSourceFiles(startPath);

		if (asHtml) {
			generateHtmlResults();
		} else {
			printResults();
		}

		generateJsResults();
		generateWebUi();
	}

	/**
		Recursively finds all source files within a given directory and its subdirectories.
		@param dir The directory to start scanning from.
	**/
	static function findSourceFiles(dir:String) {
		if (!FileSystem.isDirectory(dir)) {
			return;
		}

		var items:Array<String> = [];
		try {
			items = FileSystem.readDirectory(dir);
		} catch (e:Dynamic) {
			return; // Skip directories we cannot read (e.g., due to permissions)
		}

		for (item in items) {
			var fullPath = Path.join([dir, item]);
			var isDir = false;
			try {
				isDir = FileSystem.isDirectory(fullPath);
			} catch (e:Dynamic) {
				continue; // Skip items we can't check (e.g., broken symlinks or restricted files)
			}

			if (isDir) {
				// Skip common output/dependency directories
				var skipDirs = [".git", "node_modules", "bin", "obj", "target", "build", "vendor", ".svn"];
				if (skipDirs.indexOf(item) == -1) {
					findSourceFiles(fullPath); // Recurse into subdirectories
				}
			} else if (validExtensions.indexOf(Path.extension(fullPath).toLowerCase()) != -1) {
				processFile(fullPath);
			}
		}
	}

	/**
		Processes a single source file, looking for defined keywords within comments.
		It attempts to identify comment sections and extract the relevant text.
		@param filePath The path to the source file (relative to the execution directory).
	**/
	public static function processFile(filePath:String) {
		try {
			var content = File.getContent(filePath);
			processContent(content, filePath);
		} catch (e:Dynamic) {
			// Log errors to standard error stream without stopping the process
			Sys.stderr().writeString('Error processing file ${filePath}: ${e}\n');
		}
	}

	/**
		Processes the string content of a source file.
		@param content The text content of the file.
		@param filePath The path to the source file.
	**/
	public static function processContent(content:String, filePath:String) {
		var lines = content.split("\n");
		for (i in 0...lines.length) {
			var line = lines[i];
			var lineNumber = i + 1;

			// Simple heuristic to find potential comment parts.
			// This approach handles single-line (//, #, --) and multi-line (/* ... */) comments,
			// as well as lines starting with '*' within multi-line blocks.
			var commentStartIndex = -1;
			var possibleStarts = [];
			var markers = ["//", "/*", "#", "--"];

			for (marker in markers) {
				var idx = line.indexOf(marker);
				if (idx != -1) {
					possibleStarts.push(idx);
				}
			}

			if (possibleStarts.length > 0) {
				commentStartIndex = possibleStarts[0];
				for (idx in possibleStarts) {
					if (idx < commentStartIndex) {
						commentStartIndex = idx;
					}
				}
			} else if (line.trim().startsWith("*")) { // Catches lines like " * Some text" in multi-line comments
				commentStartIndex = line.indexOf("*");
			}

			if (commentStartIndex != -1) {
				var commentPart = line.substr(commentStartIndex);
				for (keyword in keywords) {
					var keywordIndex = commentPart.indexOf(keyword);
					if (keywordIndex != -1) {
						var textAfterKeyword = commentPart.substr(keywordIndex + keyword.length).trim();
						// Clean up common leading/trailing comment markers from the extracted text
						textAfterKeyword = ~/^\/\/\s*/.replace(textAfterKeyword, ""); // Remove leading "// "
						textAfterKeyword = ~/^\/\*\s*/.replace(textAfterKeyword, ""); // Remove leading "/* "
						textAfterKeyword = ~/^\*\s*/.replace(textAfterKeyword, ""); // Remove leading "* "
						textAfterKeyword = ~/^#\s*/.replace(textAfterKeyword, ""); // Remove leading "# "
						textAfterKeyword = ~/^--\s*/.replace(textAfterKeyword, ""); // Remove leading "-- "
						textAfterKeyword = ~/^[:\-]\s*/.replace(textAfterKeyword, ""); // Remove leading colons or hyphens and spaces
						textAfterKeyword = ~/\s*\*\/$/.replace(textAfterKeyword, ""); // Remove trailing " */"

						var relativePath = Path.normalize(filePath);
						if (relativePath.startsWith("./")) {
							relativePath = relativePath.substr(2); // Remove leading "./" for cleaner output
						}

						results.get(keyword).push({
							location: '${relativePath}:${lineNumber}',
							description: textAfterKeyword
						});
					}
				}
			}
		}
	}

	/**
		Prints the collected results to standard output, grouped by keyword.
		Each group is separated by a blank line.
	**/
	static function printResults() {
		for (keyword in keywords) {
			var keywordResults = results.get(keyword);
			if (keywordResults != null && keywordResults.length > 0) {
				Sys.stdout().writeString('$keyword\n');
				for (result in keywordResults) {
					Sys.stdout().writeString('${result.location} ${result.description}\n');
				}
				Sys.stdout().writeString('\n'); // Add a blank line between keyword groups
			}
		}
	}

	/**
		Generates an HTML report of the collected findings and saves it to a file.
	**/
	static function generateHtmlResults() {
		var html = "<!DOCTYPE html>\n<html>\n<head>\n";
		html += "<title>Durai Scan Report</title>\n";
		html += "<style>\n";
		html += "body { font-family: sans-serif; margin: 2em; background: #f9f9f9; color: #333; }\n";
		html += "h1 { color: #0056b3; }\n";
		html += "h2 { color: #d9534f; border-bottom: 1px solid #ccc; padding-bottom: 0.2em; }\n";
		html += "ul { list-style-type: none; padding-left: 0; }\n";
		html += "li { background: #fff; margin-bottom: 0.5em; padding: 0.5em; border: 1px solid #ddd; border-radius: 4px; }\n";
		html += ".path { font-weight: bold; color: #5bc0de; margin-right: 1em; }\n";
		html += ".text { color: #555; }\n";
		html += "</style>\n";
		html += "</head>\n<body>\n";
		html += "<h1>Durai Scan Report</h1>\n";

		var hasResults = false;
		for (keyword in keywords) {
			var keywordResults = results.get(keyword);
			if (keywordResults != null && keywordResults.length > 0) {
				hasResults = true;
				html += '<h2>$keyword</h2>\n';
				html += '<ul>\n';
				for (result in keywordResults) {
					html += '<li><span class="path">${result.location}</span><span class="text">${result.description}</span></li>\n';
				}
				html += '</ul>\n';
			}
		}

		if (!hasResults) {
			html += "<p>No keywords found.</p>\n";
		}

		html += "</body>\n</html>";

		var outPath = "durai_report.html";
		File.saveContent(outPath, html);
		Sys.println('HTML report generated at $outPath');
	}

	/**
		Generates a JS report of the collected findings and saves it to durai/durai.js.
	**/
	static function generateJsResults() {
		var outputData:Dynamic = {
			runAt: Date.now().getTime(),
			keywords: {}
		};

		for (keyword in keywords) {
			var keywordResults = results.get(keyword);
			if (keywordResults != null && keywordResults.length > 0) {
				Reflect.setField(outputData.keywords, keyword, keywordResults);
			}
		}

		var jsonString = Json.stringify(outputData, null, "  ");
		var jsContent = "var DURAI_RUN = " + jsonString + ";\n";

		// Use an absolute path to avoid Windows/Neko relative path locking issues
		var outputDir = Path.join([Sys.getCwd(), "durai"]);
		try {
			if (!FileSystem.exists(outputDir)) {
				FileSystem.createDirectory(outputDir);
			} else if (!FileSystem.isDirectory(outputDir)) {
				Sys.println('Warning: Cannot create directory "durai" because a file with the same name already exists.');
				return;
			}
		} catch (e:Dynamic) {
			// Sometimes file system locks or antivirus cause an exception even when successful
			if (!FileSystem.exists(outputDir) || !FileSystem.isDirectory(outputDir)) {
				Sys.println('Warning: Failed to create directory "durai": $e');
				return;
			}
		}

		var outPath = Path.join([outputDir, "run.js"]);
		File.saveContent(outPath, jsContent);
	}

	/**
		Generates the static index.html UI if it doesn't already exist.
	**/
	static function generateWebUi() {
		var outputDir = Path.join([Sys.getCwd(), "durai"]);
		try {
			if (!FileSystem.exists(outputDir)) {
				FileSystem.createDirectory(outputDir);
			} else if (!FileSystem.isDirectory(outputDir)) {
				// Do not print warning here, generateJsResults will have already printed it.
				return;
			}
		} catch (e:Dynamic) {
			if (!FileSystem.exists(outputDir) || !FileSystem.isDirectory(outputDir)) {
				return;
			}
		}

		var htmlPath = Path.join([outputDir, "index.html"]);
		var html = "<!DOCTYPE html>\n<html>\n<head>\n";
		html += "\t<meta charset=\"UTF-8\">\n";
		html += "\t<meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">\n";
		html += "\t<title>Durai</title>\n";
		html += "\t<style>\n";
		html += "\t\tbody { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background: #f4f4f9; color: #333; margin: 0; padding: 20px; }\n";
		html += "\t\t.container { max-width: 1000px; margin: 0 auto; }\n";
		html += "\t\th1 { color: #2c3e50; border-bottom: 2px solid #ddd; padding-bottom: 10px; }\n";
		html += "\t\th2 { color: #34495e; margin-top: 30px; }\n";
		html += "\t\t.count { font-size: 0.8em; color: #7f8c8d; }\n";
		html += "\t\t.meta { color: #7f8c8d; font-size: 0.9em; margin-bottom: 20px; }\n";
		html += "\t\ttable { width: 100%; border-collapse: collapse; background: #fff; box-shadow: 0 1px 3px rgba(0,0,0,0.1); border-radius: 4px; overflow: hidden; }\n";
		html += "\t\tth, td { padding: 12px 15px; text-align: left; border-bottom: 1px solid #ddd; }\n";
		html += "\t\tth { background-color: #f8f9fa; font-weight: 600; color: #333; }\n";
		html += "\t\ttr:last-child td { border-bottom: none; }\n";
		html += "\t\ttr:hover { background-color: #f1f1f1; }\n";
		html += "\t\t.location { font-family: Consolas, Monaco, 'Andale Mono', 'Ubuntu Mono', monospace; color: #e74c3c; width: 30%; white-space: nowrap; }\n";
		html += "\t</style>\n";
		html += "</head>\n<body>\n";
		html += "\t<div class=\"container\">\n";
		html += "\t\t<h1>Durai</h1>\n";
		html += "\t\t<div id=\"meta\" class=\"meta\"></div>\n";
		html += "\t\t<div id=\"app\">Loading results...</div>\n";
		html += "\t</div>\n";
		html += "\t<script src=\"run.js\"></script>\n";
		html += "\t<script>\n";
		html += "\t\twindow.onload = function() {\n";
		html += "\t\t\tvar app = document.getElementById('app');\n";
		html += "\t\t\tvar meta = document.getElementById('meta');\n";
		html += "\t\t\tif (typeof DURAI_RUN === 'undefined') {\n";
		html += "\t\t\t\tapp.innerHTML = '<p>No data found. Make sure run.js exists and is populated.</p>';\n";
		html += "\t\t\t\treturn;\n";
		html += "\t\t\t}\n";
		html += "\t\t\tvar date = new Date(DURAI_RUN.runAt);\n";
		html += "\t\t\tmeta.innerHTML = 'Last updated: ' + date.toLocaleString();\n";
		html += "\t\t\tvar html = '';\n";
		html += "\t\t\tfor (var keyword in DURAI_RUN.keywords) {\n";
		html += "\t\t\t\tif (DURAI_RUN.keywords.hasOwnProperty(keyword)) {\n";
		html += "\t\t\t\t\tvar items = DURAI_RUN.keywords[keyword];\n";
		html += "\t\t\t\t\thtml += '<h2>' + keyword + ' <span class=\"count\">(' + items.length + ')</span></h2>';\n";
		html += "\t\t\t\t\thtml += '<table><thead><tr><th>Location</th><th>Description</th></tr></thead><tbody>';\n";
		html += "\t\t\t\t\tfor (var i = 0; i < items.length; i++) {\n";
		html += "\t\t\t\t\t\thtml += '<tr><td class=\"location\">' + items[i].location + '</td><td>' + items[i].description + '</td></tr>';\n";
		html += "\t\t\t\t\t}\n";
		html += "\t\t\t\t\thtml += '</tbody></table>';\n";
		html += "\t\t\t\t}\n";
		html += "\t\t\t}\n";
		html += "\t\t\tapp.innerHTML = html || '<p>No keywords found in the last scan.</p>';\n";
		html += "\t\t};\n";
		html += "\t</script>\n";
		html += "</body>\n</html>";

		File.saveContent(htmlPath, html);
		Sys.println('Web UI generated at $htmlPath');
	}
}
