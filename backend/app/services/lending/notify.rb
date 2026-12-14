module Lending
  class Notify
    def self.call(user:, title:, body:, path:)
      user.push_subscriptions.find_each do |subscription|
        subscription.deliver(title:, body:, path:)
      end
    end
  end
end
