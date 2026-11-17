class KudoRetraction < ApplicationRecord
  belongs_to :user
  belongs_to :commentable, polymorphic: true

  validates :user_id, uniqueness: { scope: [:commentable_type, :commentable_id] }
end
