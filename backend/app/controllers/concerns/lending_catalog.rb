module LendingCatalog
  extend ActiveSupport::Concern

  included do
    before_action :ensure_lending_catalog
  end

  private
    def ensure_lending_catalog
      LendingFolder.ensure_catalog!
    end

    def lending_path
      "/colocs/#{@coloc.id}/prets"
    end
end
