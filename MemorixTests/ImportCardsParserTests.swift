import XCTest
@testable import Memorix

final class ImportCardsParserTests: XCTestCase
{
    typealias Parser = ImportCardsParser

    func testSpreadsheetPasteAndHeader()
    {
        let text = "\u{feff}Term\tDefinition\r\nEquity\tAssets - liabilities\r\nGDP\tGross domestic product\r\n"
        let result = Parser.preview(text: text, format: .automatic, skipHeader: true)
        XCTAssertEqual(result.format, .tab)
        XCTAssertEqual(result.rows.map(\.id), [2, 3])
        XCTAssertEqual(result.rows.first?.card, Parser.Card("Equity", "Assets - liabilities"))
        XCTAssertEqual(result.incomplete, 0)
    }

    func testHyphensInTermsAndDefinitions()
    {
        let preview = Parser.preview(text: "Long-term debt - Due in 1-5 years\nLoss--12", format: .automatic)
        XCTAssertEqual(preview.format, .hyphen)
        XCTAssertEqual(preview.rows.map(\.card), [Parser.Card("Long-term debt", "Due in 1-5 years"), Parser.Card("Loss", "-12")])
    }

    func testAdditionalSeparatorsStayInTheDefinition()
    {
        let result = Parser.preview(text: "Choice|A | B\nColour|blue", format: .automatic)
        XCTAssertEqual(result.format, .pipe)
        XCTAssertEqual(result.rows.first?.card?.definition, "A | B")
    }

    func testMissingValuesAreReportedWithSourceNumbers()
    {
        let result = Parser.preview(text: "One|1\n\nNo separator\n|Answer\nTerm|  \nTwo|2", format: .pipe)
        XCTAssertEqual(result.incomplete, 3)
        XCTAssertEqual(result.rows.filter { $0.card == nil }.map(\.id), [3, 4, 5])
        XCTAssertEqual(result.rows.compactMap(\.message), ["Missing separator", "Missing term", "Missing definition"])
        XCTAssertEqual(result.pairs(skipDuplicates: true).map { $0.0 }, ["One", "Two"])
    }

    func testCustomSeparatorsAndLegacyEntryPoint()
    {
        let pairs = Parser.parse(text: "A=>1;;B=> x => y", termSeparator: "=>", cardSeparator: ";;")
        XCTAssertEqual(pairs.count, 2)
        XCTAssertEqual(pairs.last?.1, "x => y")
        let tabs = Parser.parse(text: "A\t1\rB\t2", termSeparator: "\\t", cardSeparator: "\\n")
        XCTAssertEqual(tabs.map { $0.1 }, ["1", "2"])
        let blocks = Parser.parse(text: "A\n1\n\nB\n2", termSeparator: "\\n", cardSeparator: "\\n\\n")
        XCTAssertEqual(blocks.map { $0.0 }, ["A", "B"])
    }

    func testAmbiguousCustomSeparatorsBlockImport()
    {
        for separators in [("", "|"), ("-", ""), (";", ";"), (";;", ";")]
        {
            let result = Parser.preview(text: "A;;B", format: .custom,
                                        termSeparator: separators.0, cardSeparator: separators.1)
            XCTAssertNotNil(result.error)
            XCTAssertTrue(result.pairs(skipDuplicates: false).isEmpty)
        }
    }

    func testOnlyExactPairsAreDuplicates()
    {
        let result = Parser.preview(text: " Bank | River edge \nBank|Lender\nBank|Lender\nbank|Lender",
                                    format: .pipe, existing: [Parser.Card("Bank", "River edge")])
        XCTAssertEqual(result.duplicates, 2)
        XCTAssertEqual(result.rows.compactMap(\.message), ["Already in this set", "Repeated in this list"])
        XCTAssertEqual(result.pairs(skipDuplicates: false).count, 4)
        XCTAssertEqual(result.pairs(skipDuplicates: true).map { $0.0 }, ["Bank", "bank"])
    }

    func testCSVQuotesCommasAndLineNumbers()
    {
        let text = "term,definition\r\n\"x, y\",\"a \"\"pair\"\"\r\nof coordinates\"\r\npi,3.14\r\n"
        let result = Parser.preview(text: text, format: .csv, skipHeader: true)
        XCTAssertEqual(result.rows.map(\.id), [2, 4])
        XCTAssertEqual(result.rows.first?.card, Parser.Card("x, y", "a \"pair\"\nof coordinates"))
        XCTAssertEqual(result.rows.last?.card, Parser.Card("pi", "3.14"))
    }

    func testBrokenCSVIsNeverSilentlyTruncated()
    {
        let text = "A,1,2\nB,\"value\"tail\nC,3\nD,\"unclosed"
        let result = Parser.preview(text: text, format: .csv)
        XCTAssertEqual(result.incomplete, 3)
        XCTAssertEqual(result.rows.map(\.id), [1, 2, 3, 4])
        XCTAssertEqual(result.pairs(skipDuplicates: false).map { $0.0 }, ["C"])
        XCTAssertEqual(result.rows.last?.message, "Unclosed quotation mark")
    }

    func testEmptyInputProducesNoCards()
    {
        for format in Parser.Format.allCases
        {
            XCTAssertTrue(Parser.preview(text: "\r\n\n ", format: format).rows.isEmpty)
        }
    }
}
