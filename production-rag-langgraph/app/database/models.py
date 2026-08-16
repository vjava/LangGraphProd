from sqlalchemy import Column, String, DateTime, ForeignKey, JSON
from sqlalchemy.orm import declarative_base, relationship
from sqlalchemy.sql import func
from pgvector.sqlalchemy import Vector

Base = declarative_base()

class Document(Base):
    __tablename__ = 'documents'

    id = Column(String, primary_key=True)
    filename = Column(String, nullable=False)
    source = Column(String)
    document_type = Column(String)
    version = Column(String, default="1.0")
    checksum = Column(String, unique=True, index=True, nullable=False) # To prevent duplicate ingestion
    metadata_ = Column("metadata", JSON)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    chunks = relationship("DocumentChunk", back_populates="document", cascade="all, delete-orphan")

class DocumentChunk(Base):
    __tablename__ = 'document_chunks'

    id = Column(String, primary_key=True)
    document_id = Column(String, ForeignKey('documents.id', ondelete="CASCADE"), index=True)
    content = Column(String, nullable=False)
    # 768 is a standard dimension for many open-source models like nomic-embed-text
    embedding = Column(Vector(768)) 
    metadata_ = Column("metadata", JSON)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    document = relationship("Document", back_populates="chunks")
