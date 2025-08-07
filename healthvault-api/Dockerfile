# Use Ruby 3.2.0 as base image
FROM ruby:3.2.0

# Set the working directory
WORKDIR /app

# Install system dependencies
RUN apt-get update -qq && \
    apt-get install -y \
      build-essential \
      libpq-dev \
      nodejs \
      npm \
      curl \
      git \
      imagemagick \
      libvips42 \
      && rm -rf /var/lib/apt/lists/*

# Install specific Node.js version if needed
RUN curl -fsSL https://deb.nodesource.com/setup_18.x | bash - && \
    apt-get install -y nodejs

# Copy Gemfile and Gemfile.lock
COPY Gemfile Gemfile.lock ./

# Set bundle config
RUN bundle config --global frozen 1

# Install gems
RUN bundle install

# Copy the rest of the application code
COPY . .

# Create required directories
RUN mkdir -p tmp/cache tmp/pids tmp/sessions tmp/sockets storage log

# Set proper permissions
RUN chmod +x bin/rails bin/rake

# Expose port 3000
EXPOSE 3000

# Create a non-root user
RUN groupadd -r healthvault && useradd -r -g healthvault healthvault
RUN chown -R healthvault:healthvault /app
USER healthvault

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:3000/health_check || exit 1

# Default command
CMD ["rails", "server", "-b", "0.0.0.0"]