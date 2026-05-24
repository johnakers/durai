package;

import utest.Test;
import haxe.ds.StringMap;

class DuraiTest extends Test {
	public function setup() {
		Durai.keywords = ["TODO", "FIXME"];
		Durai.results = new StringMap<Array<String>>();
		Durai.results.set("TODO", []);
		Durai.results.set("FIXME", []);
	}

	public function testProcessContent() {
		var sampleCode = "class Sample {\n" + "\t// TODO: refactor this\n" + "\tpublic function new() {}\n" + "\t\n" + "\t/* FIXME: buggy logic */\n"
			+ "\tpublic function run() {}\n" + "\t// TODO - test hyphen support\n" + "}";

		Durai.processContent(sampleCode, "src/Sample.hx");

		var todos = Durai.results.get("TODO");
		utest.Assert.equals(2, todos.length);
		utest.Assert.equals("src/Sample.hx:2 refactor this", todos[0]);
		utest.Assert.equals("src/Sample.hx:7 test hyphen support", todos[1]);

		var fixmes = Durai.results.get("FIXME");
		utest.Assert.equals(1, fixmes.length);
		utest.Assert.equals("src/Sample.hx:5 buggy logic", fixmes[0]);
	}

	public function testSaveAndLoadKeywords() {
		var originalConfigPath = Durai.configPath;
		Durai.configPath = ".test_durai.json"; // Use a temporary config file for testing

		// Set custom keywords and save them to the test config file
		Durai.keywords = ["CUSTOM_TODO", "CUSTOM_FIXME"];
		Durai.saveKeywords();

		// Clear the keywords in memory and reload them from the test config
		Durai.keywords = [];
		Durai.loadKeywords();

		// Assert the keywords match what was originally saved
		utest.Assert.equals(2, Durai.keywords.length);
		utest.Assert.contains("CUSTOM_TODO", Durai.keywords);
		utest.Assert.contains("CUSTOM_FIXME", Durai.keywords);

		// Clean up the temporary file
		if (sys.FileSystem.exists(Durai.configPath)) {
			sys.FileSystem.deleteFile(Durai.configPath);
		}
		Durai.configPath = originalConfigPath;
	}

	public function testLoadInvalidConfig() {
		var originalConfigPath = Durai.configPath;
		Durai.configPath = ".test_durai_invalid.json";

		// Write invalid JSON to the config file
		sys.io.File.saveContent(Durai.configPath, "{ invalid_json ]");

		// Attempt to load keywords (should safely catch the exception and keep current keywords)
		Durai.keywords = ["DEFAULT"];
		Durai.loadKeywords();

		// Verify the application didn't crash and kept the default keywords
		utest.Assert.equals(1, Durai.keywords.length);
		utest.Assert.contains("DEFAULT", Durai.keywords);

		// Clean up the temporary file
		if (sys.FileSystem.exists(Durai.configPath)) {
			sys.FileSystem.deleteFile(Durai.configPath);
		}
		Durai.configPath = originalConfigPath;
	}
}
