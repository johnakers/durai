package;

import utest.Runner;
import utest.ui.Report;

class TestMain {
	public static function main() {
		var runner = new Runner();
		runner.addCase(new DuraiTest());
		Report.create(runner);
		runner.run();
	}
}
