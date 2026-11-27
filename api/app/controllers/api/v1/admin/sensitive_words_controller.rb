module Api
  module V1
    module Admin
      # 敏感词库维护：新增、启停、删除
      class SensitiveWordsController < Api::V1::BaseController
        def index
          authorize!("system:sensitive_word:list")

          scope = SensitiveWord.order(created_at: :desc)
          if params[:keyword].present?
            pattern = "%#{ActiveRecord::Base.sanitize_sql_like(params[:keyword].to_s.strip)}%"
            scope = scope.where("word ILIKE :q", q: pattern)
          end

          paginated = paginate(scope)

          render json: {
            items: paginated.map { |word| word_json(word) },
            meta: pagination_meta(paginated)
          }
        end

        def create
          authorize!("system:sensitive_word:create")

          word = SensitiveWord.new(word: params[:word].to_s.strip, enabled: params.fetch(:enabled, true), created_by: current_user.id)
          word.save!
          write_audit_log(
            action: "create",
            target_type: "SensitiveWord",
            target_id: word.id,
            target_label: word.word,
            after: word_json(word)
          )
          render json: word_json(word), status: :created
        end

        def update
          authorize!("system:sensitive_word:update")

          word = SensitiveWord.find(params[:id])
          before = word_json(word)
          word.update!(params.permit(:word, :enabled))
          write_audit_log(
            action: "update",
            target_type: "SensitiveWord",
            target_id: word.id,
            target_label: word.word,
            before: before,
            after: word_json(word)
          )
          render json: word_json(word.reload)
        end

        def destroy
          authorize!("system:sensitive_word:delete")

          word = SensitiveWord.find(params[:id])
          before = word_json(word)
          word.destroy!
          write_audit_log(
            action: "delete",
            target_type: "SensitiveWord",
            target_id: before["id"],
            target_label: before["word"],
            before: before
          )
          render json: { message: "删除成功" }
        end

        private

        def word_json(word)
          {
            id: word.id,
            word: word.word,
            enabled: word.enabled,
            created_at: word.created_at.iso8601
          }
        end
      end
    end
  end
end
