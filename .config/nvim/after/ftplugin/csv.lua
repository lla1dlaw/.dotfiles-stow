-- Enable csvview automatically when opening CSV files
if vim.fn.exists(":CsvViewEnable") > 0 then
	vim.cmd("CsvViewEnable")
end
