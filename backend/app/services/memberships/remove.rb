module Memberships
  class Remove
    STALE = "La situation a changé. Recharge la page pour continuer."
    REPLACEMENT = "Choisis une personne qui n'est pas déjà sur ce tour"
    TOUR = "Chaque tour doit être traité"

    def self.preview(coloc:, user:)
      new(coloc:, user:).preview
    end

    def self.call(coloc:, user:, rotations:, returned_borrow_ids:, returned_loan_ids:)
      new(coloc:, user:).call(
        rotations:,
        returned_borrow_ids:,
        returned_loan_ids:
      )
    end

    def initialize(coloc:, user:)
      @coloc = coloc
      @user = user
    end

    def preview
      {
        user: person_json(@user),
        events: orphan_events.map { |event| { id: event.id, title: event.title } },
        rotations: rotations_for.map { |rotation| rotation_json(rotation) },
        borrowed: accepted_borrowed.map { |request| borrow_json(request) },
        lent: accepted_lent.map { |request| loan_json(request) },
        owned_items: owned_items.map { |item| { id: item.id, name: item.name } }
      }
    end

    def call(rotations:, returned_borrow_ids:, returned_loan_ids:)
      membership = @coloc.memberships.find_by!(user: @user)
      Membership.transaction do
        lock_membership!(membership)
        decisions = normalize_rotations(rotations)
        tours = rotations_for
        borrowed = accepted_borrowed.to_a
        lent = accepted_lent.to_a
        assert_rotations!(tours, decisions)
        assert_ids!(borrowed, returned_borrow_ids)
        assert_ids!(lent, returned_loan_ids)
        apply_rotations!(tours, decisions)
        borrowed.each { |request| request.update!(status: "returned") }
        decline_pending_requests!
        destroy_owned_items!
        orphan_events.to_a.each(&:destroy!)
        membership.destroy!
      end
    end

    private
      def lock_membership!(membership)
        membership.lock!
      rescue ActiveRecord::RecordNotFound
        raise Error, STALE
      end

      def person_json(user)
        { id: user.id, first_name: user.first_name, last_name: user.last_name }
      end

      def person_name(user)
        "#{user.first_name} #{user.last_name}"
      end

      def orphan_events
        reminded = EventReminder.where.not(user_id: @user.id).select(:event_id)
        Event.roots.where(coloc: @coloc, created_by: @user).where.not(id: reminded).order(:id)
      end

      def rotations_for
        member_of = RotationMember.where(user: @user).select(:rotation_id)
        Rotation.where(coloc: @coloc, id: member_of).order(:id)
      end

      def rotation_json(rotation)
        taken = rotation.rotation_members.pluck(:user_id)
        candidates = @coloc.users.where.not(id: taken).where.not(id: @user.id).order(:first_name, :last_name)
        {
          id: rotation.id,
          title: rotation.title,
          sole_member: taken.size == 1,
          candidates: candidates.map { |member| person_json(member) }
        }
      end

      def accepted_borrowed
        BorrowRequest.joins(:lending_item).includes(lending_item: :owner).where(
          requester: @user,
          status: "accepted",
          lending_items: { coloc_id: @coloc.id }
        ).order(:id)
      end

      def accepted_lent
        BorrowRequest.joins(:lending_item).includes(:requester).where(
          status: "accepted",
          lending_items: { coloc_id: @coloc.id, owner_id: @user.id }
        ).order(:id)
      end

      def borrow_json(request)
        owner = request.lending_item.owner
        {
          id: request.id,
          item_name: request.lending_item.name,
          owner_name: owner ? person_name(owner) : "La coloc"
        }
      end

      def loan_json(request)
        {
          id: request.id,
          item_name: request.lending_item.name,
          borrower_name: person_name(request.requester)
        }
      end

      def owned_items
        @coloc.lending_items.where(owner: @user).order(:id)
      end

      def normalize_rotations(rows)
        Array(rows).map do |row|
          {
            id: integer_or_nil(row[:id]),
            action: row[:action].to_s,
            user_id: blank_id?(row[:user_id]) ? nil : integer_or_nil(row[:user_id])
          }
        end
      end

      def blank_id?(value)
        value.nil? || value == ""
      end

      def integer_or_nil(value)
        Integer(value, exception: false)
      end

      def assert_rotations!(tours, decisions)
        expected = tours.map(&:id).sort
        ids = decisions.map { |decision| decision[:id] }
        raise Error, STALE if ids.any?(&:nil?) || ids.uniq.sort != expected
        raise Error, TOUR if decisions.any? { |decision| !%w[replace remove].include?(decision[:action]) }

        tours.each do |rotation|
          decision = decisions.find { |entry| entry[:id] == rotation.id }
          next unless decision[:action] == "replace"
          raise Error, REPLACEMENT unless replacement_available?(rotation, decision[:user_id])
        end
      end

      def replacement_available?(rotation, user_id)
        return false if user_id.nil? || user_id == @user.id
        return false unless @coloc.memberships.exists?(user_id:)

        !rotation.rotation_members.exists?(user_id:)
      end

      def assert_ids!(records, given)
        expected = records.map(&:id).sort
        parsed = Array(given).map { |value| integer_or_nil(value) }
        raise Error, STALE if parsed.any?(&:nil?) || parsed.uniq.sort != expected
      end

      def apply_rotations!(tours, decisions)
        tours.each do |rotation|
          decision = decisions.find { |entry| entry[:id] == rotation.id }
          if decision[:action] == "replace"
            replace_member!(rotation, decision[:user_id])
          else
            rotation.drop_member(@user)
            rotation.destroy! if rotation.rotation_members.reload.none?
          end
        end
      end

      def replace_member!(rotation, user_id)
        slot = rotation.rotation_members.find_by!(user: @user)
        slot.update!(user_id:)
      rescue ActiveRecord::RecordNotUnique
        raise Error, REPLACEMENT
      end

      def decline_pending_requests!
        BorrowRequest.joins(:lending_item).where(
          requester: @user,
          status: "pending",
          lending_items: { coloc_id: @coloc.id }
        ).find_each { |request| request.update!(status: "declined") }
      end

      def destroy_owned_items!
        @coloc.lending_items.where(owner: @user).find_each(&:destroy!)
      end
  end
end
