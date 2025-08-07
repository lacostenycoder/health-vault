# HealthVault EHR System

A comprehensive Electronic Health Record (EHR) system built with Rails 7.1+ API backend and React TypeScript frontend, designed for healthcare providers with FHIR compliance and HIPAA security standards.

## 🏥 Overview

HealthVault EHR is a full-featured healthcare management system that provides:

- **Patient Management** - Complete patient records with demographics, medical history, and documents
- **Appointment Scheduling** - Advanced scheduling with provider availability and telehealth support
- **Clinical Encounters** - SOAP note documentation and encounter management
- **Laboratory Results** - Observation tracking with critical value alerts
- **Medication Management** - Prescription tracking with interaction checking
- **Provider Management** - Healthcare provider profiles and role-based access
- **FHIR Compliance** - Full FHIR R4 resource support for interoperability
- **HIPAA Security** - Comprehensive audit logging and data protection
- **Clinical Decision Support** - Drug interactions, allergy alerts, and clinical rules

## 🏗️ Architecture

```
healthvault/
├── healthvault-api/          # Rails 7.1+ API Backend
│   ├── app/
│   │   ├── controllers/      # RESTful API controllers
│   │   ├── models/           # ActiveRecord models with FHIR support
│   │   ├── services/         # Business logic and integrations
│   │   └── serializers/      # JSON API serialization
│   ├── config/               # Rails configuration
│   ├── db/                   # Database migrations and schema
│   ├── spec/                 # RSpec test suite
│   └── Dockerfile           # Container configuration
├── healthvault-frontend/     # React TypeScript Frontend
│   ├── src/
│   │   ├── components/       # Reusable UI components
│   │   ├── pages/            # Application pages
│   │   ├── hooks/            # Custom React hooks
│   │   ├── services/         # API integration layer
│   │   ├── types/            # TypeScript definitions
│   │   └── contexts/         # React context providers
│   ├── public/               # Static assets
│   └── package.json          # Dependencies and scripts
└── docker-compose.yml        # Multi-container orchestration
```

## 🚀 Quick Start

### Prerequisites

- **Docker & Docker Compose** (recommended for quick setup)
- **Ruby 3.2.0+** (if running locally)
- **Node.js 18+** (if running locally)
- **PostgreSQL 15+**
- **Redis 7+**

### Option 1: Docker Setup (Recommended)

1. **Clone the repository:**
   ```bash
   git clone <repository-url>
   cd healthvault
   ```

2. **Environment Configuration:**
   ```bash
   cp healthvault-api/.env.example healthvault-api/.env
   # Edit the .env file with your configuration
   ```

3. **Start all services:**
   ```bash
   docker-compose up -d
   ```

4. **Initialize the database:**
   ```bash
   docker-compose exec api rails db:create db:migrate db:seed
   ```

5. **Access the application:**
   - **Frontend:** http://localhost:3001
   - **API:** http://localhost:3000
   - **Database Admin:** http://localhost:8080 (Adminer)

### Option 2: Local Development Setup

#### Backend Setup

1. **Navigate to API directory:**
   ```bash
   cd healthvault-api
   ```

2. **Install dependencies:**
   ```bash
   bundle install
   ```

3. **Setup database:**
   ```bash
   rails db:create db:migrate db:seed
   ```

4. **Start the Rails server:**
   ```bash
   rails server -p 3000
   ```

#### Frontend Setup

1. **Navigate to frontend directory:**
   ```bash
   cd healthvault-frontend
   ```

2. **Install dependencies:**
   ```bash
   npm install
   ```

3. **Start the development server:**
   ```bash
   npm start
   ```

## 🗄️ Database Schema

### Core Models

#### Patients
- **Demographics:** Name, DOB, gender, contact info
- **Insurance:** Provider, policy numbers
- **Medical:** Allergies, medical history, preferred provider
- **FHIR:** Compliant patient resource mapping

#### Providers
- **Professional:** Credentials, licenses, specialties
- **Organizational:** Department, supervisor, office hours
- **Authorization:** Prescribing authority, patient access levels
- **Schedule:** Availability and appointment management

#### Encounters
- **Clinical:** SOAP notes, diagnoses, procedures
- **Administrative:** Scheduling, billing, follow-up
- **Documentation:** Complete encounter lifecycle
- **Compliance:** Audit trails and status tracking

#### Observations
- **Vital Signs:** Blood pressure, heart rate, temperature
- **Laboratory:** Lab results with reference ranges
- **Clinical:** Assessments and findings
- **Alerts:** Critical values and abnormal results

#### Medications
- **Prescriptions:** Medication details, dosages, instructions
- **Management:** Refills, interactions, allergies
- **Compliance:** Controlled substances, DEA tracking
- **Clinical:** Decision support and safety checks

#### Appointments
- **Scheduling:** Date/time, duration, location
- **Types:** Consultation, follow-up, telehealth
- **Status:** Booking lifecycle management
- **Integration:** Calendar and provider availability

## 🔌 API Documentation

### Authentication

All API endpoints require JWT authentication:

```bash
# Login
POST /api/v1/auth/login
{
  "email": "provider@hospital.com",
  "password": "password123"
}

# Use returned token in subsequent requests
Authorization: Bearer <jwt_token>
```

### Core Endpoints

#### Patients API
```bash
# Get all patients (with filtering)
GET /api/v1/patients?search=john&gender=male&page=1

# Get specific patient
GET /api/v1/patients/123

# Create patient
POST /api/v1/patients
{
  "patient": {
    "first_name": "John",
    "last_name": "Doe",
    "date_of_birth": "1990-01-01",
    "gender": "male"
  }
}

# Update patient
PUT /api/v1/patients/123

# Get patient FHIR resource
GET /api/v1/patients/123/fhir
```

#### Appointments API
```bash
# Get appointments
GET /api/v1/appointments?today=true&provider_id=456

# Create appointment
POST /api/v1/appointments
{
  "appointment": {
    "patient_id": 123,
    "provider_id": 456,
    "scheduled_at": "2024-03-15T10:00:00Z",
    "appointment_type": "consultation",
    "reason": "Annual checkup"
  }
}

# Check-in patient
POST /api/v1/appointments/789/check_in

# Get available slots
GET /api/v1/appointments/available_slots?provider_id=456&date=2024-03-15
```

#### Encounters API
```bash
# Get encounters
GET /api/v1/encounters?patient_id=123

# Start encounter
POST /api/v1/encounters/789/start

# Finish encounter (requires complete SOAP)
POST /api/v1/encounters/789/finish
```

#### Observations API
```bash
# Create lab result
POST /api/v1/observations
{
  "observation": {
    "patient_id": 123,
    "category": "laboratory",
    "code": "33747-0",
    "display_name": "Hemoglobin",
    "value_quantity": 14.5,
    "unit": "g/dL"
  }
}

# Get trending values
GET /api/v1/observations/trending?patient_id=123&code=33747-0&days=30

# Get latest vitals
GET /api/v1/observations/vitals/123
```

### FHIR Endpoints

Standard FHIR R4 resource endpoints:

```bash
# FHIR Patient Bundle
GET /api/v1/fhir/Patient

# FHIR Individual Resources
GET /api/v1/fhir/Patient/123
GET /api/v1/fhir/Observation/456
GET /api/v1/fhir/Encounter/789
```

## 🧪 Testing

### Backend Testing (RSpec)

```bash
cd healthvault-api

# Run all tests
bundle exec rspec

# Run with coverage
bundle exec rspec --format documentation

# Run specific test file
bundle exec rspec spec/models/patient_spec.rb

# Run tests matching pattern
bundle exec rspec --tag focus
```

**Coverage Goals:**
- **Models:** >90% coverage
- **Controllers:** >85% coverage  
- **Services:** >90% coverage
- **Overall:** >85% coverage

### Frontend Testing (Jest + React Testing Library)

```bash
cd healthvault-frontend

# Run all tests
npm test

# Run with coverage
npm run test:coverage

# Run in watch mode
npm test -- --watch

# Update snapshots
npm test -- --updateSnapshot
```

### Integration Testing

```bash
# API integration tests
docker-compose -f docker-compose.test.yml up --abort-on-container-exit

# End-to-end testing (if Cypress is added)
npm run e2e:open
```

## 🔒 Security & HIPAA Compliance

### Security Features

- **JWT Authentication** with automatic token refresh
- **Role-Based Access Control** (RBAC) with provider hierarchies
- **Data Encryption** for sensitive information (SSN, etc.)
- **Audit Logging** for all data access and modifications
- **Session Management** with automatic timeouts
- **API Rate Limiting** to prevent abuse

### HIPAA Compliance

- **Audit Trails:** Every patient data access is logged
- **Data Minimization:** Only necessary data is exposed
- **Access Controls:** Provider-patient relationship enforcement  
- **Breach Detection:** Suspicious activity monitoring
- **Data Retention:** Configurable retention policies
- **Encryption:** At-rest and in-transit data protection

### Audit Features

```bash
# Generate HIPAA audit report
GET /api/v1/admin/audit_logs?start_date=2024-01-01&end_date=2024-01-31

# Detect suspicious activity
GET /api/v1/reports/suspicious_activity

# Patient-specific audit trail
GET /api/v1/reports/patient_access/123
```

## 🔧 Configuration

### Environment Variables

Key environment variables (see `.env.example`):

```bash
# Database
DATABASE_URL=postgresql://user:pass@localhost/healthvault_dev
DB_HOST=localhost
DB_PORT=5432

# Redis
REDIS_URL=redis://localhost:6379/0

# Authentication
JWT_SECRET=your_secret_key_here

# FHIR
FHIR_BASE_URL=http://localhost:3000/fhir

# HIPAA
AUDIT_LOG_RETENTION_DAYS=2555
ENCRYPTION_KEY=your_encryption_key

# External Services
SMTP_SERVER=smtp.gmail.com
NEW_RELIC_LICENSE_KEY=your_key_here
```

### Provider Roles & Permissions

| Role | Permissions |
|------|------------|
| **Administrator** | Full system access, user management, reports |
| **Physician** | All patients in department, prescribing, encounters |
| **Nurse Practitioner** | All patients in department, limited prescribing |
| **Physician Assistant** | Assigned patients, supervised prescribing |
| **Nurse** | Assigned patients, vital signs, basic documentation |
| **Pharmacist** | Medication management, interaction checking |
| **Technician** | Lab results entry, basic observations |

## 📊 Clinical Decision Support

### Drug Interaction Checking

- **Database Integration:** Comprehensive drug interaction database
- **Real-time Alerts:** Automatic checking on prescription entry
- **Severity Levels:** Critical, major, moderate, minor classifications
- **Clinical Management:** Specific recommendations for interactions

### Allergy Alerts

- **Patient Safety:** Automatic allergy checking against prescriptions
- **Cross-Sensitivity:** Related allergen detection
- **Documentation:** Alert acknowledgment and override reasoning

### Laboratory Alerts

- **Critical Values:** Automatic notification for life-threatening results
- **Trending Analysis:** Pattern recognition in lab values
- **Reference Ranges:** Age and gender-specific normal ranges

## 📈 Reporting & Analytics

### Available Reports

- **Patient Summary:** Complete medical record compilation
- **Encounter Reports:** Visit documentation and billing
- **Provider Productivity:** Appointment and encounter metrics
- **System Usage:** User activity and performance metrics
- **HIPAA Audit Reports:** Compliance and breach detection

### Dashboard Metrics

- Daily appointment volume
- Patient registration trends  
- Critical lab value counts
- Medication interaction alerts
- System performance indicators

## 🚀 Deployment

### Production Deployment

1. **Environment Setup:**
   ```bash
   # Production environment file
   cp .env.example .env.production
   ```

2. **Database Preparation:**
   ```bash
   RAILS_ENV=production rails db:create db:migrate
   ```

3. **Asset Compilation:**
   ```bash
   cd healthvault-frontend
   npm run build
   ```

4. **Container Deployment:**
   ```bash
   docker-compose -f docker-compose.prod.yml up -d
   ```

### Monitoring & Maintenance

- **Health Checks:** Built-in endpoint at `/health_check`
- **Log Aggregation:** Structured JSON logging
- **Performance Monitoring:** New Relic integration ready
- **Error Tracking:** Sentry integration configured
- **Backup Strategy:** Automated database backups

## 🤝 Contributing

### Development Workflow

1. **Fork the repository**
2. **Create feature branch:** `git checkout -b feature/amazing-feature`
3. **Write tests** for new functionality
4. **Implement the feature** with proper error handling
5. **Run test suite:** Ensure all tests pass
6. **Update documentation** as needed
7. **Submit pull request** with detailed description

### Code Quality Standards

- **Ruby:** Follow RuboCop rules and Rails best practices
- **TypeScript:** Strict type checking enabled
- **Testing:** Minimum 85% code coverage
- **Security:** HIPAA compliance for all patient data handling
- **Documentation:** Update API docs for new endpoints

### Commit Convention

```bash
feat: add patient search functionality
fix: resolve appointment scheduling conflict
docs: update API documentation
test: add encounter model specs
refactor: optimize database queries
security: implement additional audit logging
```

## 📚 Additional Resources

- **FHIR R4 Specification:** [https://hl7.org/fhir/R4/](https://hl7.org/fhir/R4/)
- **HIPAA Guidelines:** [https://www.hhs.gov/hipaa/](https://www.hhs.gov/hipaa/)
- **Rails API Documentation:** [https://api.rubyonrails.org/](https://api.rubyonrails.org/)
- **React TypeScript:** [https://react-typescript-cheatsheet.netlify.app/](https://react-typescript-cheatsheet.netlify.app/)

## 📄 License

This project is licensed under the MIT License - see the [LICENSE.md](LICENSE.md) file for details.

## 🆘 Support

For support and questions:

- **Issues:** GitHub Issues for bug reports and feature requests
- **Documentation:** Check the `/docs` folder for detailed guides
- **Community:** Join our healthcare developer community discussions

---

**⚠️ Important Notice:** This software is intended for development and testing purposes. Before using in a production healthcare environment, ensure proper HIPAA compliance review, security audit, and regulatory approval as required by your jurisdiction.