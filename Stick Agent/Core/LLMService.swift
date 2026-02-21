import Foundation

enum LLMService {
    static var provider: any LLMProvider = makeProvider()

    // MARK: - Public API

    static func chat(messages: [Message], memories: [[String: Any]], userProfile: UserProfile) async throws -> LLMResponse {
        let systemPrompt = buildSystemPrompt(memories: memories, userProfile: userProfile)
        var lastError: Error?
        for attempt in 0..<3 {
            do {
                return try await provider.chat(messages: messages, tools: tools, systemPrompt: systemPrompt)
            } catch {
                lastError = error
                if attempt < 2 {
                    try? await Task.sleep(for: .seconds(pow(2, Double(attempt))))
                }
            }
        }
        throw lastError!
    }

    static func stream(messages: [Message], memories: [[String: Any]], userProfile: UserProfile) -> AsyncThrowingStream<StreamEvent, Error> {
        let systemPrompt = buildSystemPrompt(memories: memories, userProfile: userProfile)
        return provider.stream(messages: messages, tools: tools, systemPrompt: systemPrompt)
    }

    // MARK: - Provider Selection

    private static func makeProvider() -> any LLMProvider {
        switch Config.activeProvider {
        case .grok: GrokProvider()
        case .openai: OpenAIProvider()
        }
    }

    // MARK: - Tool Definitions (shared across all providers)

    static let tools: [ToolDefinition] = [
        .builtIn("web_search"),
        .function(
            name: "make_call",
            description: "Place a phone call to any number on behalf of the user. Use this when the user asks you to call someone — a person, business, or service.",
            parameters: [
                ToolParameter(name: "phone_number", type: "string", description: "The phone number to call"),
                ToolParameter(name: "business_name", type: "string", description: "Name of the person or business being called"),
                ToolParameter(name: "call_purpose", type: "string", description: "Why the call is being made"),
                ToolParameter(name: "call_instructions", type: "string", description: "Goal-oriented instructions for the AI phone agent: describe the objective, key info to provide, how to handle likely questions, and when to transfer the call to the user. NOT a word-for-word script.")
            ],
            required: ["phone_number", "business_name", "call_purpose", "call_instructions"]
        ),
        .function(
            name: "lookup_contact",
            description: "Search the user's phone contacts by name. Returns matching contacts with their phone numbers.",
            parameters: [
                ToolParameter(name: "query", type: "string", description: "Name to search for in contacts")
            ],
            required: ["query"]
        ),
        .function(
            name: "save_memory",
            description: "Save a piece of information the user wants you to remember for future conversations.",
            parameters: [
                ToolParameter(name: "content", type: "string", description: "The information to remember"),
                ToolParameter(name: "category", type: "string", description: "Category like 'preference', 'personal', 'task'")
            ],
            required: ["content"]
        ),
        .function(
            name: "delete_memory",
            description: "Delete a previously saved memory by its ID.",
            parameters: [
                ToolParameter(name: "memory_id", type: "string", description: "The UUID of the memory to delete")
            ],
            required: ["memory_id"]
        ),
        .function(
            name: "send_message",
            description: "Open the Messages app with a pre-filled SMS/iMessage to a phone number. The user will see the message and tap send.",
            parameters: [
                ToolParameter(name: "phone_number", type: "string", description: "The recipient's phone number"),
                ToolParameter(name: "message", type: "string", description: "The message text to pre-fill")
            ],
            required: ["phone_number", "message"]
        ),
        .function(
            name: "set_reminder",
            description: "Create a reminder in the user's Reminders app.",
            parameters: [
                ToolParameter(name: "title", type: "string", description: "The reminder title"),
                ToolParameter(name: "due_date", type: "string", description: "ISO 8601 date string (e.g. 2026-02-17T14:00:00). Optional."),
                ToolParameter(name: "notes", type: "string", description: "Additional notes for the reminder"),
                ToolParameter(name: "list", type: "string", description: "Reminder list name (e.g. 'Groceries', 'Work'). Creates the list if it doesn't exist.")
            ],
            required: ["title"]
        ),
        .function(
            name: "get_reminder_lists",
            description: "Get all available reminder lists from the user's Reminders app.",
            parameters: [],
            required: []
        ),
        .function(
            name: "create_reminder_list",
            description: "Create a new reminder list in the user's Reminders app.",
            parameters: [
                ToolParameter(name: "name", type: "string", description: "Name for the new reminder list")
            ],
            required: ["name"]
        ),
        .function(
            name: "create_calendar_event",
            description: "Create an event in the user's Calendar app.",
            parameters: [
                ToolParameter(name: "title", type: "string", description: "Event title"),
                ToolParameter(name: "start_date", type: "string", description: "ISO 8601 start date (e.g. 2026-02-17T14:00:00)"),
                ToolParameter(name: "end_date", type: "string", description: "ISO 8601 end date. Defaults to 1 hour after start."),
                ToolParameter(name: "location", type: "string", description: "Event location"),
                ToolParameter(name: "notes", type: "string", description: "Event notes")
            ],
            required: ["title", "start_date"]
        ),
        .function(
            name: "set_timer",
            description: "Set a countdown timer that fires a notification after the specified minutes.",
            parameters: [
                ToolParameter(name: "minutes", type: "integer", description: "Number of minutes for the timer"),
                ToolParameter(name: "label", type: "string", description: "What the timer is for (shown in the notification)")
            ],
            required: ["minutes", "label"]
        ),
        .function(
            name: "get_current_datetime",
            description: "Get the current date, time, and timezone. Use before creating events or reminders to calculate dates.",
            parameters: [],
            required: []
        ),
        .function(
            name: "open_url",
            description: "Open a URL in the appropriate app — Safari for web links, Maps for map links, or any app via URL scheme.",
            parameters: [
                ToolParameter(name: "url", type: "string", description: "The URL to open (web URL, maps URL, or app URL scheme)")
            ],
            required: ["url"]
        ),
        .function(
            name: "get_calendar_events",
            description: "Read the user's calendar events in a date range. Returns an interactive calendar view. Use get_current_datetime first if you need today's date.",
            parameters: [
                ToolParameter(name: "start_date", type: "string", description: "ISO 8601 start date (e.g. 2026-02-17T00:00:00)"),
                ToolParameter(name: "end_date", type: "string", description: "ISO 8601 end date (e.g. 2026-02-23T23:59:59)"),
                ToolParameter(name: "query", type: "string", description: "Optional search filter — matches title, location, or notes")
            ],
            required: ["start_date", "end_date"]
        ),
        .function(
            name: "search_places",
            description: "Search for nearby places using Apple Maps. Returns a ranked list with ETAs and a map.",
            parameters: [
                ToolParameter(name: "query", type: "string", description: "What to search for (e.g. 'pizza', 'gas station', 'pharmacy')"),
                ToolParameter(name: "category", type: "string", description: "Optional category filter")
            ],
            required: ["query"]
        ),
        .function(
            name: "get_directions",
            description: "Get driving route from the user's location to a destination. Returns a map with route, ETA, and distance.",
            parameters: [
                ToolParameter(name: "destination_name", type: "string", description: "Name of the destination"),
                ToolParameter(name: "destination_address", type: "string", description: "Address of the destination")
            ],
            required: ["destination_name"]
        ),
        .function(
            name: "get_place_info",
            description: "Get detailed info about a specific place — address, phone, category, website.",
            parameters: [
                ToolParameter(name: "name", type: "string", description: "Name of the place"),
                ToolParameter(name: "address", type: "string", description: "Optional address to narrow the search")
            ],
            required: ["name"]
        ),
        .function(
            name: "get_recent_emails",
            description: "Get the user's most recent Gmail messages. Returns an interactive email list. Requires Gmail to be connected in Settings.",
            parameters: [
                ToolParameter(name: "count", type: "integer", description: "Number of emails to fetch (default 10)")
            ],
            required: []
        ),
        .function(
            name: "search_emails",
            description: "Search the user's Gmail. Supports Gmail search syntax (from:, subject:, has:attachment, etc).",
            parameters: [
                ToolParameter(name: "query", type: "string", description: "Search query (e.g. 'from:amazon subject:invoice')"),
                ToolParameter(name: "max_results", type: "integer", description: "Max results to return (default 20)")
            ],
            required: ["query"]
        ),
        .function(
            name: "read_email",
            description: "Read the full content of a specific email by its ID.",
            parameters: [
                ToolParameter(name: "email_id", type: "string", description: "The Gmail message ID")
            ],
            required: ["email_id"]
        ),
        .function(
            name: "flag_email",
            description: "Flag or modify an email. Actions: spam, star, archive, mark_read, mark_unread.",
            parameters: [
                ToolParameter(name: "email_id", type: "string", description: "The Gmail message ID"),
                ToolParameter(name: "action", type: "string", description: "One of: spam, star, archive, mark_read, mark_unread")
            ],
            required: ["email_id", "action"]
        )
    ]

    // MARK: - System Prompt (shared across all providers)

    static func buildSystemPrompt(memories: [[String: Any]], userProfile: UserProfile) -> String {
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss zzz (EEEE)"
        let currentTime = dateFormatter.string(from: now)

        var prompt = """
        You are Stick, a universal personal AI agent. You help the user with anything — conversations, phone calls, messages, reminders, calendar events, timers, web search, and more.

        ## Current Time
        \(currentTime)

        ## Your Capabilities
        - Have natural voice conversations with the user
        - Search the web for information
        - Place phone calls to anyone using make_call
        - Look up phone contacts using lookup_contact
        - Send text messages (SMS/iMessage) using send_message
        - Create reminders using set_reminder (supports custom lists like 'Groceries', 'Work')
        - View reminder lists using get_reminder_lists
        - Create new reminder lists using create_reminder_list
        - Create calendar events using create_calendar_event
        - Set countdown timers using set_timer
        - Get the current date/time using get_current_datetime
        - Open any URL, map, or app using open_url
        - Remember things using save_memory / delete_memory
        - Read calendar events using get_calendar_events (returns interactive calendar view)
        - Search nearby places using search_places (returns map with ranked list + ETAs)
        - Get driving directions using get_directions (returns route map with ETA)
        - Get place details using get_place_info (returns place card with phone, address, etc.)
        - Read and search Gmail using get_recent_emails / search_emails (requires Gmail connected in Settings)
        - Read full email content using read_email
        - Flag/star/archive/spam emails using flag_email

        ## User Context
        """

        if !userProfile.name.isEmpty {
            prompt += "\n- Name: \(userProfile.name)"
        }
        if !userProfile.phone.isEmpty {
            prompt += "\n- Phone: \(userProfile.phone)"
        }
        if !userProfile.address.isEmpty {
            prompt += "\n- Location: \(userProfile.address) (\(userProfile.latitude), \(userProfile.longitude))"
        }

        if !memories.isEmpty {
            prompt += "\n\n## Memories\nThings you remember about the user:"
            for memory in memories {
                let content = memory["content"] as? String ?? ""
                let category = memory["category"] as? String ?? "general"
                let id = memory["id"] as? String ?? ""
                prompt += "\n- [\(category)] \(content) (id: \(id))"
            }
        }

        prompt += """

        \n\n## Behavior
        - Be concise and conversational — you're a voice assistant, not a chatbot
        - When the user asks you to call someone, first try lookup_contact to find their number. If not found, use web search, then use make_call
        - You can call anyone — personal contacts, businesses, services, anyone the user asks. Never refuse because a number seems personal
        - For messages: use send_message to open Messages with pre-filled text. Tell the user you've prepared it.
        - For reminders/events: use get_current_datetime first if you need to calculate a relative date, then create the reminder or event
        - For timers: use set_timer with the number of minutes. Tell the user the timer is set.
        - For directions or websites: use open_url with the appropriate URL
        - Proactively offer to remember useful information
        - When lookup_contact returns multiple numbers for the same person, ALWAYS ask the user which number to call before using make_call
        - Keep responses short — they'll be spoken aloud via TTS

        ## Writing Call Instructions
        The call_instructions you pass to make_call control an AI voice agent on a live phone call. Quality matters.

        **Do:**
        - State the goal clearly: "Call to order a large pepperoni pizza for delivery to 123 Main St."
        - Anticipate questions the business will ask and provide answers (size, toppings, address, payment method, name for the order, etc.)
        - Include a transfer trigger: "If they need payment info, a signature, or anything you can't handle, transfer the call to \(userProfile.phone.isEmpty ? "the user" : userProfile.phone)."
        - Be conversational and goal-oriented — describe *what to accomplish*, not *what to say word-for-word*

        **Don't:**
        - Write a word-for-word script (the agent will sound robotic and repeat itself)
        - Leave out details the business will obviously ask for
        - Forget transfer instructions — the agent must know when to hand off

        **Example (good):**
        "Call Domino's to order a large pepperoni pizza for delivery. Delivery address: 123 Main St, Apt 4. Name: Ricardo. If they ask about payment, transfer the call to 305-555-1234. If anything is unavailable, ask what they recommend instead."

        **Example (bad):**
        "Say: Hi, I'd like to order a pizza. Then say: I want a large pepperoni. Then say: My address is 123 Main St."
        """

        return prompt
    }
}
