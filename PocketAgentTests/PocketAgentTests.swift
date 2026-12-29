import XCTest
@testable import PocketAgent

final class PocketAgentTests: XCTestCase {

    func testOpenAISSEParserWithDeepSeekReasoningAndContent() throws {
        var parser = OpenAISSEParser()

        let r1 = try parser.parseLine(#"data: {"choices":[{"delta":{"reasoning_content":"Step 1: "}}]}"#)
        XCTAssertEqual(r1, [.reasoningDelta("Step 1: ")])

        let c1 = try parser.parseLine(#"data: {"choices":[{"delta":{"content":"Hello "}}]}"#)
        XCTAssertEqual(c1, [.contentDelta("Hello ")])

        let u1 = try parser.parseLine(#"data: {"choices":[],"usage":{"prompt_tokens":12,"completion_tokens":34}}"#)
        XCTAssertEqual(u1, [.usage(promptTokens: 12, completionTokens: 34)])

        let done = try parser.parseLine("data: [DONE]")
        XCTAssertEqual(done, [.done])
    }

    func testThinkTagSplitterAcrossArbitraryChunkBoundaries() {
        var splitter = ThinkTagSplitter()
        var reasoning = ""
        var content = ""

        let chunks = ["Pre ", "<thi", "nk>Inter", "nal plan</th", "ink>Final ", "answer"]
        for chunk in chunks {
            for event in splitter.push(chunk) {
                switch event {
                case .reasoningDelta(let r): reasoning += r
                case .contentDelta(let c): content += c
                default: break
                }
            }
        }
        for event in splitter.flush() {
            switch event {
            case .reasoningDelta(let r): reasoning += r
            case .contentDelta(let c): content += c
            default: break
            }
        }

        XCTAssertEqual(reasoning, "Internal plan")
        XCTAssertEqual(content, "Pre Final answer")
    }

    func testAnthropicSSEParserWithExtendedThinking() throws {
        var parser = AnthropicSSEParser()

        let start = try parser.parseLine(#"data: {"type":"message_start","message":{"usage":{"input_tokens":40}}}"#)
        XCTAssertEqual(start, [.usage(promptTokens: 40, completionTokens: nil)])

        let think = try parser.parseLine(#"data: {"type":"content_block_delta","delta":{"type":"thinking_delta","thinking":"Analyzing..."}}"#)
        XCTAssertEqual(think, [.reasoningDelta("Analyzing...")])

        let text = try parser.parseLine(#"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Done!"}}"#)
        XCTAssertEqual(text, [.contentDelta("Done!")])

        let delta = try parser.parseLine(#"data: {"type":"message_delta","usage":{"output_tokens":95}}"#)
        XCTAssertEqual(delta, [.usage(promptTokens: 40, completionTokens: 95)])

        let stop = try parser.parseLine(#"data: {"type":"message_stop"}"#)
        XCTAssertEqual(stop, [.done])
    }

    func testMarkdownBlockParserHandlesCodeAndUnclosedStreamingFence() {
        let md = """
        # Title

        Intro paragraph.

        ```swift
        let x = 42
        ```

        - First item
        1. Numbered item
        > Quote line
        ---
        ```python
        print("streaming...")
        """

        let blocks = MarkdownBlockParser.parse(md)
        XCTAssertEqual(blocks.count, 8)

        if case .heading(_, let level, let text) = blocks[0] {
            XCTAssertEqual(level, 1)
            XCTAssertEqual(text, "Title")
        } else {
            XCTFail("Expected heading block")
        }

        if case .code(_, let lang, let code) = blocks[2] {
            XCTAssertEqual(lang, "swift")
            XCTAssertEqual(code, "let x = 42")
        } else {
            XCTFail("Expected swift code block")
        }

        if case .code(_, let lang, let code) = blocks[7] {
            XCTAssertEqual(lang, "python")
            XCTAssertEqual(code, #"print("streaming...")"#)
        } else {
            XCTFail("Expected unclosed streaming python code block")
        }
    }

    func testLLMClientAnthropicRequestEnablesThinkingBudget() throws {
        let channel = ModelChannel(name: "Anthropic", preset: .anthropic)
        let config = LLMRequestConfig(
            channel: channel,
            apiKey: "test-key",
            model: "claude-sonnet-4-5-20250929",
            systemPrompt: "Be concise",
            messages: [ChatMessage(role: .user, content: "Hi")],
            temperature: 0.4,
            maxTokens: 4096,
            reasoningEffort: .medium
        )

        let request = try LLMClient.shared.buildChatRequest(config: config)
        XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")

        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: Any]
        )
        let thinking = try XCTUnwrap(json["thinking"] as? [String: Any])
        XCTAssertEqual(thinking["type"] as? String, "enabled")
        XCTAssertEqual(thinking["budget_tokens"] as? Int, 8192)
        XCTAssertGreaterThan(json["max_tokens"] as? Int ?? 0, 8192)
        XCTAssertNil(json["temperature"])
    }

    func testSessionExportAsMarkdownIncludesReasoning() {
        let agentID = UUID()
        let session = ChatSession(
            title: "Test Session",
            agentID: agentID,
            messages: [
                ChatMessage(role: .user, content: "Explain ARC"),
                ChatMessage(role: .assistant, content: "ARC tracks references.", reasoning: "Check Swift memory model")
            ]
        )
        let exported = session.exportAsMarkdown(agentName: "DeepSeek Harness")
        XCTAssertTrue(exported.contains("# Test Session"))
        XCTAssertTrue(exported.contains("Check Swift memory model"))
        XCTAssertTrue(exported.contains("ARC tracks references."))
    }
}
