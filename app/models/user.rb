class User < ApplicationRecord
  has_many :notes, dependent: :destroy
  has_many :api_keys, dependent: :destroy

  validates :email, presence: true, uniqueness: true

  # Creates the user if needed, rotates their token, and returns the raw token.
  # Only the SHA256 digest is stored, so the raw token can't be shown again.
  def self.generate_token!(email)
    token = SecureRandom.hex(24)
    user = find_or_initialize_by(email: email.to_s.strip.downcase)
    user.api_token_digest = digest(token)
    user.save!
    token
  end

  def self.from_token(token)
    return if token.blank?

    find_by(api_token_digest: digest(token))
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token)
  end
end
