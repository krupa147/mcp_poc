module Api
  module V1
    # REST access to the same notes the MCP tools expose, scoped to the key's user.
    class NotesController < BaseController
      MAX_LIMIT = 100

      def index
        limit = params.fetch(:limit, 10).to_i.clamp(1, MAX_LIMIT)
        notes = current_user.notes.order(created_at: :desc).limit(limit)
        render json: { data: notes.map { |n| serialize(n) } }
      end

      def show
        render json: { data: serialize(current_user.notes.find(params[:id])) }
      end

      def create
        note = current_user.notes.create!(params.expect(note: %i[title body]))
        render json: { data: serialize(note) }, status: :created
      end

      private

      def serialize(note)
        note.as_json(only: %i[id title body created_at])
      end
    end
  end
end
