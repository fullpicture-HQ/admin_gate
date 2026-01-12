# frozen_string_literal: true

class ApplicationController < ActionController::Base
  def index
    render plain: "Welcome"
  end

  def public_action
    render plain: "Public"
  end
end
