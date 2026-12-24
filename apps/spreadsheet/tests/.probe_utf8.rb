import bytes
import files
import Spreadsheet
set p to "tests/.probe_utf8.bin"
set bad to bytes.text([255, 254, 123])
say "badtype=" + to_text(is_text(bad)) + " len=" + to_text(length(bytes.from_text(bad)))
try
  files.write(p, bad)
  say "wrote"
catch e
  say "write err " + to_text(e)
end
if files.exists(p) then
  try
    set r to files.read(p)
    say "read ok len=" + to_text(length(r))
  catch e
    say "read err " + to_text(e)
  end
  say "anchored=" + to_text(Spreadsheet.read_text_limited_quiet(p, 100).ok) + " err=" + to_text(Spreadsheet.read_text_limited_quiet(p, 100).error)
  files.delete(p)
end
