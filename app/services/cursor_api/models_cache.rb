# frozen_string_literal: true

module CursorApi
  class ModelsCache
    # Returns cached list of available LLM models from the Cursor API.
    # Cached for 6 hours since the model list changes infrequently.
    # Falls back to an empty array if the API call fails.
    # Each element is normalized to { "id" => "...", "name" => "..." }.
    # @return [Array<Hash>] Array of model hashes with 'id', 'name' keys.
    def self.available_models
      Rails.cache.fetch("cursor_api_models", expires_in: 6.hours) do
        response = CursorApi::Client.new.list_models
        raw = if response.is_a?(Hash)
                response["models"] || response["data"] || []
              else
                Array(response)
              end
        normalize(raw)
      end
    rescue CursorApi::Client::Error, CursorApi::Client::AuthenticationError => e
      Rails.logger.warn("Failed to fetch Cursor models: #{e.message}")
      []
    end

    # Normalize varied API response shapes into a consistent array of hashes.
    # Handles: array of strings, array of hashes, or mixed.
    def self.normalize(raw)
      Array(raw).map do |item|
        case item
        when Hash
          { "id" => (item["id"] || item[:id]).to_s, "name" => (item["name"] || item[:name] || item["id"] || item[:id]).to_s }
        when String
          { "id" => item, "name" => humanize_model_id(item) }
        else
          nil
        end
      end.compact
    end

    # Convert an API model id like "claude-4-sonnet" to "Claude 4 Sonnet"
    def self.humanize_model_id(id)
      id.to_s.tr("-", " ").gsub(/\b\w/, &:upcase)
    end

    # Bust the cache (e.g. from a rake task or admin action)
    def self.clear!
      Rails.cache.delete("cursor_api_models")
    end
  end
end
