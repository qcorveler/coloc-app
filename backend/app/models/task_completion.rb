class TaskCompletion < ApplicationRecord
  belongs_to :task
  belongs_to :user, optional: true

  validates :occurrence_on, presence: { message: "est obligatoire" }
  validates :completed_at, presence: { message: "est obligatoire" }
  validates :occurrence_on, uniqueness: { scope: :task_id }
end
