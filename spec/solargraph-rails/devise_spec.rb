require 'spec_helper'

RSpec.describe Solargraph::Rails::Devise do
  let(:api_map) { Solargraph::ApiMap.new }

  it "includes devise modules" do
    # Solargraph 0.62.0 through 0.63.0 do not extend classes defined in gems with the
    # ClassMethods of the ActiveSupport::Concern modules they include:
    # https://github.com/castwide/solargraph/pull/1469 removed the convention
    # that did; https://github.com/castwide/solargraph/pull/1476 restores it.
    # Keyed on exact versions, so a later release that is still broken
    # fails here rather than being skipped silently.
    skip "ActiveSupport::Concern class methods missing; see castwide/solargraph#1476" if %w[0.62.0 0.62.1 0.62.2 0.63.0].include?(Solargraph::VERSION)

    filename = nil
    map = rails_workspace do |root|
      root.write_file 'app/models/awesome_user.rb', <<~RUBY
        class AwesomeUser < ActiveRecord::Base
          devise :registerable, :confirmable, :timeoutable, timeout_in: 12.hours
        end
      RUBY

      filename = root.write_file 'app/controllers/pages_controller.rb', <<~RUBY
        class PagesController < ApplicationController
          def index
            curr
            AwesomeUser.new.conf
          end
        end
      RUBY
    end

    expect(completion_at(filename, [3, 23], map)).to include("confirm")
  end

  it 'includes multi-word devise modules by their constant names' do
    load_string 'app/models/user.rb', <<~RUBY
      class User < ActiveRecord::Base
        devise :database_authenticatable, :confirmable
      end
    RUBY

    includes = api_map.pins.select { |pin| pin.is_a?(Solargraph::Pin::Reference::Include) && pin.closure.path == 'User' }
    expect(includes.map(&:name)).to eq(['Devise::Models::DatabaseAuthenticatable', 'Devise::Models::Confirmable'])
  end
end
