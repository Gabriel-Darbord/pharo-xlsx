import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import org.apache.poi.ss.SpreadsheetVersion;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.xssf.usermodel.XSSFSheet;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;

/**
 * Make with Apache POI the edits that random_edits.py wrote for its simple workbooks.
 *
 * <pre>java -cp JARS PoiEdit.java FOLDER EDITED</pre>
 *
 * A line of the file edits.tsv in FOLDER has the name of a workbook, the edit, the sheet, the place, the
 * number of rows or columns and the new name. The edited workbooks go to EDITED. compare_poi.py compares them
 * with those of the library.
 */
public class PoiEdit {
    private static void edit(XSSFWorkbook workbook, String[] fields) {
        XSSFSheet sheet = workbook.getSheet(fields[2]);
        int place = fields[3].isEmpty() ? 0 : Integer.parseInt(fields[3]) - 1;
        int count = fields[4].isEmpty() ? 0 : Integer.parseInt(fields[4]);
        // POI moves a block, and only the references to it. So the block goes to the end of the sheet.
        int lastRow = SpreadsheetVersion.EXCEL2007.getLastRowIndex();
        int lastColumn = SpreadsheetVersion.EXCEL2007.getLastColumnIndex();
        switch (fields[1]) {
            case "insertRows":
                sheet.shiftRows(place, lastRow - count, count);
                break;
            case "removeRows":
                for (int row = place; row < place + count; row++) {
                    if (sheet.getRow(row) != null) sheet.removeRow(sheet.getRow(row));
                }
                sheet.shiftRows(place + count, lastRow, -count);
                break;
            case "insertColumns":
                sheet.shiftColumns(place, lastColumn - count, count);
                break;
            case "removeColumns":
                for (Row row : sheet) {
                    for (int column = place; column < place + count; column++) {
                        if (row.getCell(column) != null) row.removeCell(row.getCell(column));
                    }
                }
                sheet.shiftColumns(place + count, lastColumn, -count);
                break;
            case "renameSheet":
                workbook.setSheetName(workbook.getSheetIndex(sheet), fields[5]);
                break;
            case "moveSheet":
                workbook.setSheetOrder(fields[2], place);
                break;
            case "removeSheet":
                workbook.removeSheetAt(workbook.getSheetIndex(sheet));
                break;
            default:
                throw new IllegalArgumentException(fields[1]);
        }
    }

    public static void main(String[] arguments) throws Exception {
        Path folder = Path.of(arguments[0]);
        Path edited = Path.of(arguments[1]);
        Files.createDirectories(edited);
        for (String line : Files.readAllLines(folder.resolve("edits.tsv"), StandardCharsets.UTF_8)) {
            String[] fields = line.split("\t", -1);
            // A workbook opened by its path would be saved there when it is closed.
            try (InputStream in = Files.newInputStream(folder.resolve(fields[0]));
                    XSSFWorkbook workbook = new XSSFWorkbook(in);
                    OutputStream out = Files.newOutputStream(edited.resolve(fields[0]))) {
                edit(workbook, fields);
                workbook.write(out);
            } catch (RuntimeException error) {
                Files.deleteIfExists(edited.resolve(fields[0]));
                System.out.println(line + ": " + error);
            }
        }
    }
}
