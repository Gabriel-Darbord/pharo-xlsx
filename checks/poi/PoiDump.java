import java.io.BufferedWriter;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.apache.poi.openxml4j.opc.OPCPackage;
import org.apache.poi.openxml4j.opc.PackageAccess;
import org.apache.poi.ss.usermodel.CellType;
import org.apache.poi.ss.usermodel.DateUtil;
import org.apache.poi.ss.usermodel.Name;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Cell;
import org.apache.poi.ss.usermodel.FormulaError;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.xssf.usermodel.XSSFCell;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;

/**
 * Write what Apache POI reads in workbooks as lines of text, those of the class XLSXDump of the
 * package XLSX-Checks.
 *
 * <pre>java -cp JARS PoiDump.java FOLDER DUMPS</pre>
 *
 * POI is the second judge: compare_dumps.py asks it where Pharo and openpyxl differ.
 */
public class PoiDump {
    private static final LocalDateTime EPOCH = LocalDateTime.of(1901, 1, 1, 0, 0);
    private final BufferedWriter out;

    private PoiDump(BufferedWriter out) {
        this.out = out;
    }

    private static String field(String text) {
        StringBuilder result = new StringBuilder();
        for (int index = 0; index < text.length(); index++) {
            char each = text.charAt(index);
            boolean lone = Character.isSurrogate(each)
                    && !(Character.isHighSurrogate(each)
                            && index + 1 < text.length()
                            && Character.isLowSurrogate(text.charAt(index + 1)))
                    && !(Character.isLowSurrogate(each)
                            && index > 0
                            && Character.isHighSurrogate(text.charAt(index - 1)));
            if (each < 32 || each == 92 || (each >= 127 && each <= 160) || lone) {
                result.append(String.format("\\x%04x", (int) each));
            } else {
                result.append(each);
            }
        }
        return result.toString();
    }

    private void line(String... fields) throws Exception {
        out.write(Stream.of(fields).map(PoiDump::field).collect(Collectors.joining("\t")));
        out.write("\n");
    }

    private void cell(XSSFCell cell) throws Exception {
        CellType type = cell.getCellType();
        String formula = "";
        if (type == CellType.FORMULA) {
            formula = "=" + cell.getCellFormula();
            type = cell.getCachedFormulaResultType();
        }
        String kind;
        String text;
        switch (type) {
            case BLANK:
                if (formula.isEmpty()) return;
                kind = "none";
                text = "";
                break;
            case BOOLEAN:
                kind = "boolean";
                text = String.valueOf(cell.getBooleanCellValue());
                break;
            case ERROR:
                kind = "error";
                text = cell.getErrorCellString();
                break;
            case STRING:
                kind = "string";
                text = cell.getStringCellValue();
                if (text.length() > 32767) {
                    text = text.length() + " characters from " + text.substring(0, 50);
                }
                break;
            default:
                double number = cell.getNumericCellValue();
                String raw = cell.getCTCell().getV();
                if (raw == null || raw.isEmpty()) {
                    if (formula.isEmpty()) return;
                    kind = "none";
                    text = "";
                } else if (DateUtil.isCellDateFormatted(cell)) {
                    LocalDateTime date = cell.getLocalDateTimeCellValue();
                    kind = "date";
                    text = date == null ? "" : String.valueOf(Duration.between(EPOCH, date).toMillis());
                } else {
                    kind = "float";
                    text = String.format("%016x", Double.doubleToLongBits(number));
                }
        }
        String format = cell.getCellStyle().getDataFormatString();
        line("C", cell.getReference(), kind, text, format == null ? "" : format, formula);
    }

    private void dump(File file) throws Exception {
        try (OPCPackage container = OPCPackage.open(file, PackageAccess.READ);
                XSSFWorkbook workbook = new XSSFWorkbook(container)) {
            for (Name name : workbook.getAllNames()) {
                int sheet = name.getSheetIndex();
                line("N", sheet < 0 ? "" : workbook.getSheetName(sheet), name.getNameName(), name.getRefersToFormula());
            }
            for (Sheet sheet : workbook) {
                int index = workbook.getSheetIndex(sheet);
                line("S", sheet.getSheetName(), workbook.getSheetVisibility(index).name()
                        .replace("VERY_HIDDEN", "veryHidden").replace("VISIBLE", "visible").replace("HIDDEN", "hidden"));
                for (Row row : sheet) {
                    for (Cell each : row) {
                        try {
                            cell((XSSFCell) each);
                        } catch (RuntimeException error) {
                            line("E", error.getClass().getSimpleName(), String.valueOf(error.getMessage()),
                                    ((XSSFCell) each).getReference());
                        }
                    }
                }
                List<String> areas = new ArrayList<>();
                sheet.getMergedRegions().forEach(each -> areas.add(each.formatAsString()));
                Collections.sort(areas);
                line("M", String.join(" ", areas));
            }
        } catch (Exception | StackOverflowError | OutOfMemoryError error) {
            line("E", error.getClass().getSimpleName(), String.valueOf(error.getMessage()));
        }
    }

    public static void main(String[] arguments) throws Exception {
        Path dumps = Path.of(arguments[1]);
        Files.createDirectories(dumps);
        File[] files = new File(arguments[0]).listFiles((folder, name) -> name.matches(".*\\.xls[xm]"));
        for (File file : files) {
            Path path = dumps.resolve(file.getName() + ".txt");
            try (BufferedWriter out = Files.newBufferedWriter(path, StandardCharsets.UTF_8)) {
                new PoiDump(out).dump(file);
            }
        }
    }
}
