package;

import haxe.macro.Expr;

class BuildMacro {
#if macro
    public static function incrementBuildNumber() {
        var buildFile = "buildnumber.txt";
        var buildNum = 0;
        
        if (sys.FileSystem.exists(buildFile)) {
            var content = sys.io.File.getContent(buildFile);
            var parsed = Std.parseInt(content);
            if (parsed != null) {
                buildNum = parsed;
            }
        }
        
        buildNum++;
        sys.io.File.saveContent(buildFile, Std.string(buildNum));
        Sys.println('Build number: ' + buildNum);
    }
#end

    macro public static function getBuildNumber():Expr {
        var buildFile = "buildnumber.txt";
        var buildNum = "Unknown";
        if (sys.FileSystem.exists(buildFile)) {
            buildNum = sys.io.File.getContent(buildFile);
        }
        return macro $v{buildNum};
    }
}
